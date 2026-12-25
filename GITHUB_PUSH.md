# Push FC Custom Arena to GitHub

1. Extract the final source ZIP and open the `FC_Custom_Arena` folder (the one containing `project.godot`) in VS Code.
2. Create an empty GitHub repository named `FC-Custom-Arena`. Choose visibility based on whether you want the source publicly available. Leave initialization with README and .gitignore unchecked because those files are already included.
3. Open Git Bash in the extracted project directory and configure your Git identity if it has not already been configured.

```bash
git init -b main
git add .
git status
git commit -m "Initial release: FC Custom Arena v1.0.0"
git remote add origin https://github.com/YOUR_USERNAME/FC-Custom-Arena.git
git push -u origin main
```

Replace `YOUR_USERNAME` with your actual GitHub username. GitHub may prompt you to authenticate.

If you already created a repository containing commits, clone that repository first, then copy this ZIP's source files into the clone while preserving its `.git` directory. Review changes and commit them normally. Do not force-push over existing work.

## Sharing the Android APK

The APK is separately compiled and test-signed. If you want people to download the game from GitHub, create a release for tag `v1.0.0` and attach the previously delivered APK to that release. Publishing is optional. The source archive intentionally excludes all APKs, Android SDKs, engine binaries, temporary caches and signing keys.

APK installation on physical Android phones and two-device LAN gameplay still require testing. Do not mark the build as production-ready until those checks are complete.
