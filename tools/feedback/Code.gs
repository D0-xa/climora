// Saves feedback from the app in this Google Sheet, and its screenshots in a
// folder in Google Drive. See README.md.
//
// It only listens to the proxy, which knows the secret. The proxy passes on what
// anyone sends it, so nothing in the feedback is trusted.

const MAX_PER_HOUR = 30;
const LIMITS = { kind: 20, message: 2000, email: 200, about: 200 };

const FOLDER = 'Climora feedback';
const HEADINGS = [
  'Received',
  'Kind',
  'Message',
  'Email',
  'App and phone',
  'Screenshot',
];

// Set to true to get an email for each message.
const SEND_EMAIL = false;

// Run this once in the editor. It asks for the access the script needs, and shows
// the secret to give to the proxy.
function setUp() {
  const properties = PropertiesService.getScriptProperties();
  if (!properties.getProperty('SECRET')) {
    properties.setProperty(
      'SECRET',
      (Utilities.getUuid() + Utilities.getUuid()).replace(/-/g, ''),
    );
  }
  folder();
  console.log('FEEDBACK_SECRET: ' + properties.getProperty('SECRET'));
}

function doPost(e) {
  const secret = PropertiesService.getScriptProperties().getProperty('SECRET');
  if (!secret || e.parameter.secret !== secret) {
    return answer({ ok: false, error: 'forbidden' });
  }

  let feedback;
  try {
    feedback = JSON.parse(e.postData.contents);
  } catch (error) {
    return answer({ ok: false, error: 'invalid' });
  }
  const [kind, message, email, about] = Object.keys(LIMITS).map((key) =>
    clean(feedback && feedback[key], LIMITS[key]),
  );
  if (!message) return answer({ ok: false, error: 'invalid' });
  let screenshot = '';

  // One at a time, so that the count is right.
  const lock = LockService.getScriptLock();
  if (!lock.tryLock(10000)) return answer({ ok: false, error: 'busy' });
  try {
    const cache = CacheService.getScriptCache();
    const hour = 'count-' + Math.floor(Date.now() / 3600000);
    const count = Number(cache.get(hour) || 0);
    if (count >= MAX_PER_HOUR) return answer({ ok: false, error: 'busy' });
    cache.put(hour, String(count + 1), 3600);

    const sheet = SpreadsheetApp.getActiveSpreadsheet().getSheets()[0];
    // Also adds headings that came with a newer version of this script.
    sheet.getRange(1, 1, 1, HEADINGS.length).setValues([HEADINGS]);
    screenshot = save(feedback.screenshot);
    sheet.appendRow([new Date(), kind, message, email, about, screenshot]);
  } finally {
    lock.releaseLock();
  }

  if (SEND_EMAIL) {
    MailApp.sendEmail(
      Session.getEffectiveUser().getEmail(),
      'Climora feedback: ' + kind,
      [message, '', 'From: ' + (email || 'no address'), about, screenshot].join(
        '\n',
      ),
    );
  }
  return answer({ ok: true });
}

// Saves the picture and returns its link. The app always sends a JPEG. The message
// matters more, so it is kept if the picture can't be.
function save(screenshot) {
  if (!screenshot) return '';
  try {
    const bytes = Utilities.base64Decode(String(screenshot));
    // Every JPEG starts with FF D8 FF. Apps Script's bytes are signed.
    if (bytes[0] !== -1 || bytes[1] !== -40 || bytes[2] !== -1) {
      return 'Not a picture';
    }
    const name =
      Utilities.formatDate(new Date(), 'UTC', 'yyyy-MM-dd HH.mm.ss') + '.jpg';
    return folder()
      .createFile(Utilities.newBlob(bytes, 'image/jpeg', name))
      .getUrl();
  } catch (error) {
    console.error(error);
    return "Couldn't be saved";
  }
}

// Remembered by id, so it can be renamed or moved.
function folder() {
  const properties = PropertiesService.getScriptProperties();
  const id = properties.getProperty('FOLDER');
  if (id) {
    try {
      const saved = DriveApp.getFolderById(id);
      if (!saved.isTrashed()) return saved;
    } catch (error) {
      // Deleted for good.
    }
  }
  const made = DriveApp.createFolder(FOLDER);
  properties.setProperty('FOLDER', made.getId());
  return made;
}

// The apostrophe keeps Sheets from running text such as =IMPORTXML(...) as a
// formula. It isn't shown in the cell.
function clean(value, limit) {
  const text = String(value == null ? '' : value).trim().slice(0, limit);
  return /^[=+\-@\t\r]/.test(text) ? "'" + text : text;
}

function answer(result) {
  return ContentService.createTextOutput(JSON.stringify(result)).setMimeType(
    ContentService.MimeType.JSON,
  );
}
