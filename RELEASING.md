# CBC Family Roku releases

For a sideload test, open Actions → Package Roku channel, select a successful master push, and download the preview ZIP under Artifacts. You can also use Run workflow for a preview. Artifacts expire after 30 days.

To publish a GitHub release, choose a new vMAJOR.MINOR.BUILD tag on the tested commit. For example, if v1.0.3 is unused:

```sh
git switch master
git pull --ff-only origin master
git tag v1.0.3
git push origin v1.0.3
```

The tag push creates a GitHub release with generated notes and CBCFamily-Roku-v1.0.3.zip. Alternatively, publish a release with a new version tag in GitHub's Releases UI. The workflow attaches the ZIP to an existing release and leaves matching assets alone. Use a new tag for changes. Keep the built-in Actions token enabled with permission to write releases.

For local packaging run `python3 scripts/package_roku.py` for a preview or supply a version tag as the argument. Both modes disable DEBUG in the packaged manifest. A release stamps the three version numbers into that copy. The working tree manifest stays unchanged. Extend the package allowlist if adding new asset formats or directories.

Use the CBCFamily-Roku ZIP for developer-mode sideloading. GitHub's source archives have an extra directory. This workflow does not sign the app or submit it to Roku.

## Retry a failed publish

Open Actions → Package Roku channel → Run workflow. Select master for the current workflow and enter the existing version tag in release_tag. The workflow checks out that tag for the build and verifies the ZIP checksum before publishing. Leave the field blank for a preview. Re-running the old job uses its original workflow.
