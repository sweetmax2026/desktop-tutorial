#!/bin/zsh
set -euo pipefail
project_dir="${0:A:h:h}"
helper_sign_mode="${PANG_SHORTCUT_SIGN_MODE:-anyone}"
case "$helper_sign_mode" in anyone|people-who-know-me) ;; *) exit 2 ;; esac
python3 "$project_dir/scripts/make-notification-shortcut.py" "$project_dir/build/PangNotificationHelper.unsigned.shortcut"
destination="$project_dir/Resources/NotificationFocus/Pang 通知助手.shortcut"
mkdir -p "${destination:h}"
temporary="$project_dir/build/Pang 通知助手.shortcut"
/usr/bin/shortcuts sign --mode "$helper_sign_mode" --input "$project_dir/build/PangNotificationHelper.unsigned.shortcut" --output "$temporary"
cp "$temporary" "$destination"
print -r -- "$helper_sign_mode" > "$project_dir/Resources/NotificationFocus/signing-mode.txt"
echo "Prepared notification helper ($helper_sign_mode)."
