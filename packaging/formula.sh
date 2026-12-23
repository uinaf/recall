#!/bin/sh
set -eu

version=$1 sums=$2
echo "$version" | grep -Eqx '[0-9]+\.[0-9]+\.[0-9]+' || { echo "$version is not a release version" >&2; exit 1; }

sha() {
  found=$(awk -v name="recall-$version-$1.tar.gz" '$2 == name { print $1 }' "$sums")
  echo "$found" | grep -Eqx '[0-9a-f]{64}' || { echo "no checksum for $1 $version" >&2; exit 1; }
  echo "$found"
}
mac=$(sha macos-arm64)
arm=$(sha linux-arm64)
x64=$(sha linux-x64)
base=https://github.com/uinaf/recall/releases/download/v$version/recall-$version

cat <<END
class Recall < Formula
  desc "Find and cite local coding conversations"
  homepage "https://github.com/uinaf/recall"
  license "MIT"

  livecheck do
    url :stable
    strategy :github_latest
  end

  on_macos do
    depends_on arch: :arm64
    depends_on macos: :sequoia

    on_arm do
      url "$base-macos-arm64.tar.gz"
      sha256 "$mac"
    end
  end

  on_linux do
    on_arm do
      url "$base-linux-arm64.tar.gz"
      sha256 "$arm"
    end
    on_intel do
      url "$base-linux-x64.tar.gz"
      sha256 "$x64"
    end
  end

  def install
    bin.install "recall"
    prefix.install "NOTICE"
  end

  test do
    assert_match "recall #{version} ", shell_output("#{bin}/recall --version")
    assert_match '"index":"missing"', shell_output("RECALL_HOME=#{testpath}/index #{bin}/recall doctor")
  end
end
END
