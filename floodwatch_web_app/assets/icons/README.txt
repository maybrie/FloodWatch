Place your logo file here with this exact name:

app_icon.png

Recommended source image:
- Square PNG
- 1024x1024 pixels
- Transparent background optional

After adding app_icon.png, run:
PowerShell:
scripts\generate_launcher_icons.ps1

Or, from PowerShell explicitly:
powershell -ExecutionPolicy Bypass -File scripts\generate_launcher_icons.ps1

For this Flutter module project:
- The script automatically handles the module layout (.android and .ios).
- If you run flutter clean, rerun the script before flutter run.
