#!/bin/bash
set -euo pipefail
dir="$(mktemp -d)"
trap 'rm -rf "$dir"' EXIT
for size in 16 32 64 128 256 512 1024; do
  sips -z "$size" "$size" "$1" --out "$dir/$size.png" >/dev/null
done
# Wrap the PNG representations in the macOS icon family container.
perl -e '
  my ($dir) = @ARGV;
  my $body = "";
  for (qw(icp4:16 icp5:32 icp6:64 ic07:128 ic08:256 ic09:512 ic10:1024 ic11:32 ic12:64 ic13:256 ic14:512)) {
    my ($tag,$size) = split /:/;
    open my $fh, "<", "$dir/$size.png" or die $!;
    local $/;
    my $data = <$fh>;
    $body .= pack("a4N",$tag,8+length($data)).$data;
  }
  print pack("a4N","icns",8+length($body)),$body;
' "$dir" > "$2"
