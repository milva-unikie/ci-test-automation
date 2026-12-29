<!--
    Copyright 2022-2026 TII (SSRC) and the Ghaf contributors
    SPDX-License-Identifier: CC-BY-SA-4.0
-->

# ci-test-automation

Robot Framework suites and libraries for running tests on Ghaf NixOS with real hardware.

## Nix Flake usage

### Basic test running

To enter a shell which has the `ghaf-robot` wrapper for running the Robot
Framework, run `nix shell`.

Alternatively, you can build the package with `nix build` and the wrapper will
appear at `result/bin/ghaf-robot`.

### Devshell

To enter a devshell, where you can run `robot` (instead of the wrapper) and all
the Python dependencies are available, run `nix develop`.

Use `robocop-check` to preview formatting and lint fixes without editing files.
Use `robocop-fix` to apply formatting and available lint fixes.

With no arguments, both commands scan the checkout's `Robot-Framework` directory from anywhere in
the repo. Pass a `.robot` or `.resource` file or a directory to limit the scope to that path.

## Nightly HW regression analysis

See the [local analyzer instructions](tools/nightly-analysis/README.md).
The analyzer currently generates local reports; CI publication is being prepared.

## drcontrol.py

For more information, see [drcontrol-README.md](./drcontrol/drcontrol-README.md).

## kmtronic_4ch_control.py and kmtronic_4ch_status.py

For more information, see [README.md](./KMTronic/README.md).

## Git commit hook

When contributing to this repo you should take the git commit hook into use.

The commit message hook checks for common mistakes using the
[current Ghaf commit message guidelines](https://github.com/tiiuae/ghaf/blob/main/CONTRIBUTING.md#commit-message-guidelines).

The Robocop pre-commit hook checks staged `.robot` and `.resource` files for formatting and lint issues.
Run `git hook run pre-commit` in the devshell to see what the hook reports before committing.

### Installing git hooks

Entering `nix develop` installs commit message and the Robocop pre-commit hooks automatically. You can also install the commit message hook separately with `./githooks/install-git-hooks.sh`.

If you have branches before the git hooks were committed to the repo, you'll have to either rebase them on top of main branch or cherry pick the git hooks commit into your branch.

Also note that any existing commit messages in any branch won't be checked, only new commit messages will be checked.

If you encounter any issues with the hooks, please report them. You can remove either hook by deleting its symlink from `.git/hooks`.

## Licensing

This repository uses following licenses:

| License Full Name                                          | SPDX Short Identifier                                       | Description            |
| ---------------------------------------------------------- | ----------------------------------------------------------- | ---------------------- |
| Apache License 2.0                                         | [Apache-2.0](https://spdx.org/licenses/Apache-2.0.html)     | Source code            |
| GNU General Public License                                 | [GPLv3](https://www.gnu.org/licenses/gpl-3.0.en.html)       | Source code: drcontrol |
| Creative Commons Attribution Share Alike 4.0 International | [CC-BY-SA-4.0](https://spdx.org/licenses/CC-BY-SA-4.0.html) | Documentation          |

See [LICENSE.Apache-2.0](./LICENSES/LICENSE.Apache-2.0), [LICENSE.GPLv3](./LICENSES/LICENSE.GPLv3), and [LICENSE.CC-BY-SA-4.0](./LICENSES/LICENSE.CC-BY-SA-4.0) for the full license text.
