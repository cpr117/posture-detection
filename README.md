# Posture Assistant

[中文 README](docs/README.zh.md)

Posture Assistant uses your Mac’s camera to monitor your sitting posture. If poor posture persists, the app can alert you with macOS notifications and on-screen effects. It processes camera frames locally and never saves or uploads photos or videos.

## Install and launch

You need macOS 14 or later, Go 1.21 or later, and the Xcode Command Line Tools.

Run this command from the project root to build, install, and launch the app.

```bash
./script/build_and_run.sh --verify
```

After installation, search for 「坐姿助手」 in Spotlight to open the app.

If you installed a version with the previous application identifier, quit it and move it out of `~/Applications` before rebuilding. The new app needs camera and notification permissions again, and you will need to recalibrate.

To build an app bundle without installing or launching it, run `./script/build_and_run.sh --build`. The output is `dist/坐姿助手.app`. The default ad-hoc signature is intended for local use. A Developer ID signature and notarization are needed for ordinary distribution outside the Mac App Store.

## Privacy

Camera frames and body landmarks are processed locally. The app saves only calibration values and preferences on your Mac. Closing the window or hiding the preview does not stop detection. Choose **Pause detection** (「暂停检测」) in the menu bar or quit the app to turn off the camera.

## Set up posture detection

1. On first launch, allow camera access. Allow notifications if you want macOS alerts.
2. Choose a camera view and position the camera.
   - **Front view** — Use your MacBook’s built-in camera to detect when you lower your head or sit too close to the camera.
   - **Side view** — Place the camera to your left or right at about shoulder height. Keep your head, shoulders, and hips in frame. This view detects a lowered head, forward leaning, and signs of rounded shoulders.
3. Click **Sit up straight and calibrate** (「坐直并校准」) and sit naturally upright for 3 seconds. You can also make an OK gesture beside your face for about 1 second. When the prompt appears, move your hand out of frame and sit upright for the countdown. The prompt appears even when the main window is closed.
4. Check that the app shows **Calibrated** (「已校准」). Click **Test notification** (「测试通知」) to check macOS alerts. To try an on-screen effect, select one under **Reminder effects** (「提醒特效」) and click **Preview** (「预览」).
5. Close the window to keep monitoring your posture in the background.

Calibrate each view separately. Recalibrate whenever you change seats or adjust the camera angle.

## Posture reminders

- In the main window, enter a whole number from 1 to 60 seconds in **Reminder delay** (「提醒延迟」). Press Return or click elsewhere to confirm. You can also use the plus and minus buttons. The app saves the setting automatically and keeps the elapsed time when you change it.
- By default, the app reminds you after 15 consecutive seconds of poor posture. Automatic reminders are at least 30 seconds apart. Changing from one poor posture to another keeps the timer running. If you lower your head for 10 seconds and immediately lean forward for 5 seconds, the reminder fires at 15 seconds.
- The timer resets when you return to normal posture. It also stops if detection is interrupted, you switch views, or the app cannot assess your posture.
- Reminders pause when you leave your seat. Detection resumes automatically when you return to the frame.
- Click the Posture Assistant icon in the menu bar to open the window, pause or resume detection, or quit. Pausing or quitting turns off the camera.

The app uses your saved delay. On first use, it reads `notification.delay` from [config/config.yaml](config/config.yaml). To change the minimum interval between reminders, edit `notification.interval` and rebuild the app. Both settings are in seconds.

### Reminder effects

The app saves your choice automatically. You can use effects alongside macOS notifications. Effects still work if you deny notification permission or set `notification.enable` to `false`. Previewing an effect leaves the reminder timer unchanged.

| Option | Effect |
| --- | --- |
| None (「无」) | Turns off effects and keeps your notification settings |
| Screen border (「屏幕描边」) | Shows an orange border around every display |
| Soft glow (「柔光」, default) | Shows a soft orange glow around the edges of every display |
| Text prompt (「文字提示」) | Shows the posture issue and a suggested adjustment for 3 seconds in the center of the display with the active window |

The border and glow stay visible from the first reminder until your posture returns to normal, even if the posture issue changes. Effects disappear when you leave your seat, pause detection, start calibration, or the app cannot assess your posture. A preview of the border or glow ends after 2 seconds.

## Troubleshooting

- **Camera unavailable** — Go to **System Settings → Privacy & Security → Camera** and allow access for 「坐姿助手」. Restart the app if needed.
- **Posture undetected** — Open **Camera preview** (「相机预览」) and adjust the framing so the body parts needed for your view are clearly visible.
- **Missing notifications** — Check **System Settings → Notifications → 坐姿助手** and your Focus settings.

## License

[MIT License](LICENSE) for the project's own code. The third-party models in `models/` retain their original license notices.
