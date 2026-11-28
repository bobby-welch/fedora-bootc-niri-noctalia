#!/usr/bin/bash
# dracut bug: for rd.luks.uuid without a crypttab entry, parse-crypt.sh doubles
# the backslashes in the systemd-cryptsetup@ unit name it hands to initqueue.
# udev keeps backslashes literal (udev(7)) and initqueue writes the job with
# printf %q, so the doubling is never undone and the redundant start fails at
# every unlock ("Unit systemd-cryptsetup@luks\\x2d... not found").
# Removes the doubling. Fails the build if dracut's code changed: then recheck
# the bug upstream and drop this patch if it's fixed.
set -euo pipefail

files=(/usr/lib/dracut/modules.d/*crypt/parse-crypt.sh)
test "${#files[@]}" = 1
f=${files[0]}

line=$(cat <<'EOF'
luksname="$(str_replace "$luksname" '\' '\\')"
EOF
)

count=$(grep -cF -- "$line" "$f" || true)
if [ "$count" != 3 ]; then
    echo "patch-dracut-crypt: expected the doubling line 3 times in $f, found $count" >&2
    exit 1
fi

# Rewrite in place (cat keeps the file's owner, mode and label).
LINE=$line awk 'index($0, ENVIRON["LINE"]) == 0' "$f" > /tmp/parse-crypt.sh
cat /tmp/parse-crypt.sh > "$f"
rm /tmp/parse-crypt.sh

test "$(grep -cF -- "$line" "$f" || true)" = 0
sh -n "$f"
echo "patch-dracut-crypt: removed the doubling from $f"
