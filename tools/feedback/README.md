# Feedback sheet

The app's feedback form posts to a Google Apps Script, which adds a row to a
private Google Sheet. Without an address in `.env`, the app hides the form.

## Setting it up

1. Create a Google Sheet. Keep it private.
2. Open **Extensions > Apps Script**, and replace the code there with
   [`Code.gs`](Code.gs). Set `SEND_EMAIL` to `true` for an email per message.
3. Choose **Deploy > New deployment > Web app**. Set **Execute as** to yourself
   and **Who has access** to **Anyone**, so that the app can post without a
   Google account. This does not share the sheet.
4. Allow the access it asks for. Google warns that it hasn't verified the app,
   because the script is your own.
5. Copy the web app's address, which ends in `/exec`, into `.env`:

   ```
   FEEDBACK_URL=https://script.google.com/macros/s/.../exec
   ```

After changing the script, use **Deploy > Manage deployments > Edit > New
version**. A new deployment would get another address.

## Limits

The address ships inside the app, so anyone could post to it. The script accepts
30 messages an hour, cuts long text and stops formulas from running. If it is
abused, archive the deployment and make a new one.
