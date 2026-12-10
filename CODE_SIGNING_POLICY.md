# Code signing policy

Free code signing provided by [SignPath.io](https://signpath.io), certificate by [SignPath Foundation](https://signpath.org).

This covers the Windows installers of **Warcrest Companion** (`Warcrest Companion_X.Y.Z_x64-setup.exe` and
`Warcrest Companion_X.Y.Z_x64_en-US.msi`), released on this repository's
[Releases page](https://github.com/fantasyglassui/Warcrest/releases) as `companion-vX.Y.Z`.
Nothing else is signed with this certificate: not the add-on (plain Lua, run by the game),
and not other projects' files.

## How a signed release is made
- Every signed file is built by GitHub Actions (`.github/workflows/companion.yml`) from the
  source in this public repository, at a tagged commit. Nothing built on a personal computer is signed.
- Each signing request is approved by hand by an approver below, after checking the build
  came from this repository and the commit is the one being released.
- Signed files carry the product name "Warcrest Companion" and the release's version number.

## Team
| Role | Who |
|------|-----|
| Authors (change the code) | [Fantasy Glass UI](https://github.com/fantasyglassui) |
| Reviewers (review outside pull requests) | [Fantasy Glass UI](https://github.com/fantasyglassui) |
| Approvers (approve each signing) | [Fantasy Glass UI](https://github.com/fantasyglassui) |

All team members use two-factor sign-in on GitHub and SignPath.

## Privacy
Warcrest Companion reads one file, `SavedVariables/Warcrest.lua` in your World of Warcraft
folder, and sends the guild export saved in it to one place: `https://www.warcrest-addon.com/api/upload`,
with the upload key you give it. It sends nothing else and talks to no other system. It
only uploads after you set it up with your key, and you can quit it from its icon
by the clock. See the [privacy policy](https://www.warcrest-addon.com/privacy).

## Installing and removing
- Setup asks whether to start Companion with your computer (a checkbox you can change any
  time in its window). It makes no other changes to your system.
- To remove it: Windows Settings > Apps > Installed apps > Warcrest Companion > Uninstall.
  Its settings file, `%APPDATA%\Warcrest\companion.json`, can then be deleted.

## Reporting a problem
Open an [issue](https://github.com/fantasyglassui/Warcrest/issues) or email
fantasyglassui@gmail.com.
