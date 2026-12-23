# user-needed

- Tap Allow in Telegram (🔐 Approvals) when the SigningAgent asks to sign **GeneralsXZH 1.04 (10)** `de.jvim.generalszh` (resign for a manual upload). The first request, job 998edfc1 on 2026-12-23 ~11:50, ended "you did not approve", so the signed .xcarchive could not be handed out. Reply "sign it again" and the bot runs `testflight.py --signed-archive-only` on the archive that is already built. Blocks todo item "Signed .xcarchive of the iOS app".
