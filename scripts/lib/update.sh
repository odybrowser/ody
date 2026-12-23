# shellcheck shell=bash
# The release key's public half; the private one stays in the login keychain of the Mac that packages releases.
public_key="${ODY_UPDATE_PUBLIC_KEY-eDjeBP2yYS9oZLs+pR28csRJvBvVy0/ezwVG9ave9oY=}"

# Stapling changes the archive. Sign only the bytes Sparkle will download.
write_update_feed() {
  local archive="$1" feed="$2" app_version="$3" build_number="$4"
  local signature
  : "${repo_root:?source chromium.sh before signing updates}"
  signature="$("$repo_root/.build/swift/artifacts/sparkle/Sparkle/bin/sign_update" \
    ${ODY_UPDATE_KEY_FILE:+--ed-key-file "$ODY_UPDATE_KEY_FILE"} "$archive")" ||
    die "the update was not signed; without the private key, set ODY_UPDATE_PUBLIC_KEY= to package without the updater"
  # sign_update signs with the key it finds and never compares it with the one the build verifies updates by.
  swift "$repo_root/scripts/lib/update_signature.swift" "$public_key" \
    "$(sed -n 's/.*sparkle:edSignature="\([^"]*\)".*/\1/p' <<< "$signature")" "$archive" || {
    die "the update's signature does not verify with ODY_UPDATE_PUBLIC_KEY; it was signed with another key"
  }
  cat > "$feed" <<FEED
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
    <channel>
        <title>New Version Available</title>
        <item>
            <title>New Version Available</title>
            <pubDate>$(LC_ALL=C date -u "+%a, %d %b %Y %H:%M:%S +0000")</pubDate>
            <sparkle:version>$build_number</sparkle:version>
            <sparkle:shortVersionString>$app_version ($build_number)</sparkle:shortVersionString>
            <sparkle:minimumSystemVersion>14.0.0</sparkle:minimumSystemVersion>
            <enclosure url="https://github.com/odybrowser/ody/releases/download/v$app_version/$(basename "$archive")" $signature type="application/octet-stream"/>
        </item>
    </channel>
</rss>
FEED
}
