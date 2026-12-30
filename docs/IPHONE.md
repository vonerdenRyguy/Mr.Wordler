# Mr. Wordler on an iPhone (no Mac needed)

GitHub's Mac machines build the iPhone app. There are two ways to get it onto phones:

- **TestFlight** (needs the Apple Developer Program, $99 a year): friends install from a link, and each build works for 90 days.
- **The free way**: a cable, a PC, and a new install every 7 days. It is at the bottom.

The game needs **iOS 13 or newer** (iPhone 6s and up). On an iPad it runs as an iPhone app.

## TestFlight: set it up once

Only the account's owner can do these steps, after Apple says yes to the sign-up.

### 1. Tell Apple about the game

1. Go to developer.apple.com/account and open **Identifiers**. Press **+**, pick **App IDs**, then **App**.
2. Description: `Mr Wordler`. Bundle ID: **Explicit**, `com.wordler.mrwordler`. In the list, tick only **Sign In with Apple**. Press **Register**.
3. Go to appstoreconnect.apple.com, open **Apps**, press **+** and **New App**: iOS, the name, English, that bundle ID, and any SKU (`mrwordler`).

### 2. Make the key GitHub signs with

1. In App Store Connect, open **Users and Access**, then **Integrations**. The first time, press **Request Access**; Apple may take a while to say yes.
2. Under **Team Keys**, press **Generate API Key**. Name: `GitHub`. Access: **Admin** (Apple only lets an Admin use the signing it keeps for you).
3. Download the `.p8` file. **Apple gives it only once**, so keep a copy somewhere safe. Never put it in this project: the project is public.
4. On the same page, note the **Key ID** and the **Issuer ID**. The **Team ID** is on developer.apple.com/account under Membership details.

### 3. Give GitHub the key

On github.com, open the project, then **Settings > Secrets and variables > Actions**, and press **New repository secret** for each:

| Name | What goes in it |
|---|---|
| `APPLE_TEAM_ID` | the Team ID |
| `APPLE_API_KEY_ID` | the Key ID |
| `APPLE_API_ISSUER_ID` | the Issuer ID |
| `APPLE_API_KEY` | all the text in the `.p8` file (open it in Notepad), with its first and last lines |

`IOS_GOOGLE_SERVICE_INFO` (family online) is there already.

### 4. Switch on "Continue with Apple"

Without this the button is there but signing in fails.

1. On developer.apple.com/account, open **Keys**, press **+**, name it `Sign in`, tick **Sign In with Apple**, press **Configure** and pick the game. Download that `.p8` file too (also only once) and note its Key ID.
2. Open **Identifiers**, press **+**, pick **Services IDs**: description `Mr Wordler sign in`, identifier `com.wordler.mrwordler.signin`. Open it, tick **Sign In with Apple**, press **Configure**: the game as the primary App ID, the domain `mr-wordler.firebaseapp.com`, and the return URL `https://mr-wordler.firebaseapp.com/__/auth/handler`.
3. In the Firebase console, open **Authentication > Sign-in method > Add new provider > Apple**. Switch it on and fill in the Services ID, the Team ID, this Key ID and all the text of this key.

Signing in works with just the switch. The other boxes are for "Delete my account": Apple wants its own side ended too, and that needs the key.

## TestFlight: send a new version

1. On github.com, open **Actions**, pick **iPhone build**, press **Run workflow**, tick **Send to TestFlight** and press the green button. It takes about 20 minutes.
2. In App Store Connect, open the game and its **TestFlight** tab. The build shows up once Apple has processed it.
3. **Your own iPhone:** make a group under **Internal Testing** and add yourself. No review.
4. **Friends:** make a group under **External Testing**, add the build, and send it for review. Apple checks the first one before anyone can install it. After that, press **Create Public Link** and send the link.
5. Friends install Apple's **TestFlight** app, then open the link.

## Before friends can get it (Apple's review)

- **Sign in with Apple** (rule 4.8: a game with "Continue with Google" must also offer a sign-in that can hide your email). Built 2026-12-30, iPhones only, never tried on a real iPhone. Try it before the review: sign in, back out of the sheet, sign out and in again, and delete the account.
- Someone who signs in with Apple can't yet sign in on an Android phone.
- **A privacy page** that opens on the web (`firebase/hosting/privacy`, still a draft and not put online). It should also say the game can delete an account itself (Account page).

## The free way (7 days at a time)

GitHub's free Mac machines build the iPhone app, and Sideloadly on a Windows PC puts it on the phone, signed with a free Apple ID.

**Limits of the free route:**
- The app stops opening after **7 days**. Reinstall it the same way to get another 7 days; the save is kept.
- At most 3 apps installed this way per iPhone.
- **Family online works on iPhone** (Google sign-in, or the under-13 sign-in without an email), as long as the build's run shows the notice "Firebase config added". It hasn't been tried on a real iPhone yet.
- Emailed sign-in links are hidden on iPhones: they need more set-up on our website first.

### 1. Get the iPhone app file

1. Sign in on github.com and open the repo's **Actions** tab.
2. Pick **iPhone build** on the left.
3. Open the newest run with a green tick, or press **Run workflow** (leave "Send to TestFlight" unticked) to make a fresh one (it takes about 15-20 minutes).
4. At the bottom of the run, under **Artifacts**, download **MrWordler-iPhone-N**.
5. Unzip it. Inside is `MrWordler-unsigned.ipa`.

### 2. Set up the PC (once)

1. Install **iTunes** and **iCloud** from apple.com: the download versions, *not* the Microsoft Store ones (Sideloadly can't see the Store versions).
2. Install **Sideloadly** from sideloadly.io.

### 3. Install on the iPhone

1. Plug the iPhone into the PC and tap **Trust** on the phone.
2. Open Sideloadly and drag in `MrWordler-unsigned.ipa`.
3. Type your Apple ID email and press **Start**. Sign in with your Apple ID password when Sideloadly asks. Using a spare Apple ID just for this is fine.
4. On the iPhone, go to Settings > Privacy & Security > **Developer Mode** and turn it on. The phone restarts.
5. Go to Settings > General > **VPN & Device Management**, tap your Apple ID and tap **Trust**.
6. Open Mr. Wordler.

### Every 7 days

Plug the phone in and repeat step 3 with the same file, or with a newer build. Nothing on the phone is lost.
