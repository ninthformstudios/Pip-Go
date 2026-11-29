# Use the real app in your browser (no Mac, $0)

The **Remote watch simulator** workflow builds the current branch, runs PIP-GO on an Apple Watch SE (40 mm)
simulator on GitHub's free macOS machine, and gives you a link to use it from any browser: laptop or phone.

## Start a session

1. Open **Actions › Remote watch simulator › Run workflow**:
   https://github.com/ninthformstudios/Pip-Go/actions/workflows/remote-sim.yml
2. Branch `claude/gallant-cannon-o6rox5`, choose how many minutes (default 60), **Run workflow**.
3. About 8–10 minutes later (build + simulator boot), open the link page — works on a phone:
   https://github.com/ninthformstudios/Pip-Go/blob/claude/gallant-cannon-o6rox5/Testing/live/LINK.md
   (It also shows if the session ended or failed, and why.) The link is in the run's log too.
4. Open the link, enter your `REMOTE_VNC_PASSWORD` secret (password only).

## Use it

- Click = tap · drag = swipe · mouse wheel over the watch = Digital Crown · **▲ / ▼ Crown** buttons on a phone.
- **Restart app (boot)** relaunches PIP-GO from its boot sequence.
- The picture updates a few times a second, so animations look choppier than on the watch.
- The session ends after the minutes you chose. Cancel the run to end it early.

## Notes

- Change the secret in **Settings › Secrets and variables › Actions** if it has been shared anywhere.
- The link only works while the run is in progress. Each session has a new link.
- Physical Crown feel, haptics and wrist raise still need the watch.
- Before posting the link, the session checks that the viewer can read the watch screen and that a test tap
  reaches the simulator. If a check fails, the run stops with the reason instead of posting a dead link.
