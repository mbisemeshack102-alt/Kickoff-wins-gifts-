# LiveKit Voice Chat Setup

The Flutter client and secure token Edge Function are included. LiveKit API credentials must remain on the server and must never be added to Flutter source code or GitHub.

## 1. Create a LiveKit Cloud project
1. Open https://cloud.livekit.io/ and sign in.
2. Create a project.
3. Copy the WebSocket URL, API Key, and API Secret from the project's API keys page.

## 2. Add Supabase Edge Function Secrets
Open https://supabase.com/dashboard/project/mljecunjrfgicasyhwac/settings/functions and add these three secrets:
- LIVEKIT_URL = the project's LiveKit WebSocket URL (wss://...)
- LIVEKIT_API_KEY = the LiveKit API key
- LIVEKIT_API_SECRET = the LiveKit API secret

Do not put these values in chat, Dart code, or GitHub.

## 3. Deploy the token function
The function name is `livekit-token`. It authenticates the signed-in user and only issues a token to the tournament creator, that tournament's group owner/admin, or a player whose tournament access request is approved.

## 4. Use the app
Open a tournament > Match Room > VOICE CHAT. Allow microphone access. Tap the microphone button to mute/unmute, or press and hold the green button to talk and release to mute.

The browser version requires HTTPS and microphone permission. Android requires microphone permission.
