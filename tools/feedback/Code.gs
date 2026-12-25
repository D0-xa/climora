// Saves feedback from the app in this Google Sheet. See README.md.
//
// Anyone who takes the app apart can find this script's address, so it trusts
// nothing it is sent.

const MAX_PER_HOUR = 30;
const LIMITS = { kind: 20, message: 2000, email: 200, about: 200 };

// Set to true to get an email for each message.
const SEND_EMAIL = false;

function doPost(e) {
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
    if (sheet.getLastRow() === 0) {
      sheet.appendRow(['Received', 'Kind', 'Message', 'Email', 'App and phone']);
    }
    sheet.appendRow([new Date(), kind, message, email, about]);
  } finally {
    lock.releaseLock();
  }

  if (SEND_EMAIL) {
    MailApp.sendEmail(
      Session.getEffectiveUser().getEmail(),
      'Climora feedback: ' + kind,
      [message, '', 'From: ' + (email || 'no address'), about].join('\n'),
    );
  }
  return answer({ ok: true });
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
