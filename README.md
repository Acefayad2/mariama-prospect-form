# Savage Business HQ

Mariama Savage's personal contact and follow-up workspace. It has no login and
does not send authentication or marketing email. Contacts are stored in the
dedicated **Mariama App** Supabase project, with a local browser fallback.

For each contact, Mariama can record what the person needs, generate an editable
response draft, copy it, or open it in her text/email app. Nothing is sent
automatically.

- `public/index.html` — the complete mobile/desktop app
- `ios/` — the native Capacitor/Xcode app with Apple Contacts access
- `supabase/migrations/` — contacts table and no-login access policy
- Netlify publishes only `public/`

## iPhone build

The native app asks for Contacts permission once, then syncs contacts to the
existing Supabase endpoint when the app opens or returns to the foreground.

1. Install the full Xcode app and select it with `xcode-select`.
2. Run `npm install` and `npm run mobile:sync`.
3. Open `ios/App/App.xcodeproj` in Xcode.
4. Select the Apple Developer team under Signing & Capabilities.
5. Run on a real iPhone before uploading an archive to TestFlight.
