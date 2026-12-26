# Feedback sheet

The app's feedback form goes through the [proxy](../proxy/README.md) to a Google
Apps Script. It adds a row to a private Google Sheet, and saves the screenshot, if
there is one, in a private folder in Google Drive.

## Setting it up

1. Create a Google Sheet. Keep it private.
2. Open **Extensions > Apps Script**, and replace the code there with
   [`Code.gs`](Code.gs). Set `SEND_EMAIL` to `true` for an email per message.
3. Choose **setUp** at the top and press **Run**. Allow the access it asks for.
   Google warns that it hasn't verified the app, because the script is your own.
   The log below then shows the secret.
4. Choose **Deploy > New deployment > Web app**. Set **Execute as** to yourself
   and **Who has access** to **Anyone**, so that the proxy can post without a
   Google account. This does not share the sheet or the folder.
5. Give the web app's address, which ends in `/exec`, and the secret to the proxy.
   Run these in `tools/proxy`:

   ```bash
   npx wrangler@4.158.0 secret put FEEDBACK_URL
   npx wrangler@4.158.0 secret put FEEDBACK_SECRET
   ```

After changing the script, use **Deploy > Manage deployments > Edit > New
version**. A new deployment would get another address.

## Limits

The script ignores anyone who doesn't know the secret. It accepts 30 messages an
hour, cuts long text, stops formulas from running, and saves only JPEG pictures. To
change the secret, delete `SECRET` under **Project settings > Script properties**
and do steps 3 and 5 again.
