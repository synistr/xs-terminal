#!/bin/bash
# Installs the newest build of the terminal app on the iPhone XS, as a package (Sileo shows it as "Terminal").
# Undo: ssh iphone-xs-root dpkg -r com.fkeil.terminal
set -euo pipefail
cd "$(dirname "$0")"
run=${1:-$(gh run list -R synistr/xs-terminal -w terminal.yml -L 10 --json databaseId,conclusion,number -q '[.[] | select(.conclusion == "success")][0].databaseId')}
number=$(gh run view "$run" -R synistr/xs-terminal --json number -q .number)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
gh run download "$run" -R synistr/xs-terminal -n app -D "$work"
echo "Installing build $number"
tar -C "$work" -cf - Terminal.app.tar.gz -C "$PWD" entitlements.plist | ssh iphone-xs-root "
    set -e
    rm -rf /var/jb/tmp/terminal && mkdir /var/jb/tmp/terminal && cd /var/jb/tmp/terminal
    tar -xf -
    mkdir -p deb/DEBIAN deb/var/jb/Applications
    tar -C deb/var/jb/Applications --no-same-owner -xzf Terminal.app.tar.gz
    app=deb/var/jb/Applications/Terminal.app
    chown -R root:wheel deb && chmod -R u=rwX,go=rX deb && chmod 755 \$app/Terminal \$app/login
    ldid -Sentitlements.plist \$app/login
    ldid -Sentitlements.plist \$app/Terminal
    printf '%s\n' 'Package: com.fkeil.terminal' 'Name: Terminal' 'Version: 1.$number' 'Architecture: iphoneos-arm64' \
        'Section: Terminal Support' 'Maintainer: Florian' 'Description: Terminal with Ghostty'\''s engine' > deb/DEBIAN/control
    printf '%s\n' '#!/var/jb/bin/sh' 'uicache -p /var/jb/Applications/Terminal.app' > deb/DEBIAN/postinst
    printf '%s\n' '#!/var/jb/bin/sh' 'if [ \"\$1\" = remove ]; then uicache -u /var/jb/Applications/Terminal.app; fi; true' > deb/DEBIAN/prerm
    chmod 755 deb/DEBIAN/postinst deb/DEBIAN/prerm
    dpkg-deb -b deb terminal.deb > /dev/null
    dpkg -i terminal.deb
    cd / && rm -rf /var/jb/tmp/terminal
    ls -la /var/jb/Applications/Terminal.app"
