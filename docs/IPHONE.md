# Mr. Wordler on an iPhone (free, no Mac)

GitHub's free Mac machines build the iPhone app, and Sideloadly on a Windows PC puts it on the phone, signed with a free Apple ID.

**Limits of the free route:**
- The app stops opening after **7 days**. Reinstall it the same way to get another 7 days; the save is kept.
- At most 3 apps installed this way per iPhone.
- **Family online works on iPhone** (Google sign-in, or the under-13 sign-in without an email), as long as the build's run shows the notice "Firebase config added". It hasn't been tried on a real iPhone yet.
- Emailed sign-in links will never work on the free route; they need a paid Apple account.

## 1. Get the iPhone app file

1. Sign in on github.com and open the repo's **Actions** tab.
2. Pick **iPhone build (unsigned)** on the left.
3. Open the newest run with a green tick, or press **Run workflow** to make a fresh one (it takes about 15-20 minutes).
4. At the bottom of the run, under **Artifacts**, download **MrWordler-iPhone-N**.
5. Unzip it. Inside is `MrWordler-unsigned.ipa`.

## 2. Set up the PC (once)

1. Install **iTunes** and **iCloud** from apple.com: the download versions, *not* the Microsoft Store ones (Sideloadly can't see the Store versions).
2. Install **Sideloadly** from sideloadly.io.

## 3. Install on the iPhone

1. Plug the iPhone into the PC and tap **Trust** on the phone.
2. Open Sideloadly and drag in `MrWordler-unsigned.ipa`.
3. Type your Apple ID email and press **Start**. Sign in with your Apple ID password when Sideloadly asks. Using a spare Apple ID just for this is fine.
4. On the iPhone, go to Settings > Privacy & Security > **Developer Mode** and turn it on. The phone restarts.
5. Go to Settings > General > **VPN & Device Management**, tap your Apple ID and tap **Trust**.
6. Open Mr. Wordler.

## Every 7 days

Plug the phone in and repeat step 3 with the same file, or with a newer build. Nothing on the phone is lost.

## Later: TestFlight (paid)

With the Apple Developer Program ($99 a year), the same GitHub build can be signed and sent to TestFlight. Friends then install from a link: no cable, no PC, and each build lasts 90 days.
