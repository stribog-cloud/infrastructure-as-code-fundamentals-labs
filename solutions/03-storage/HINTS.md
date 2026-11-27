# Hints: unit 3 practice (web-2 gets a data disk, is rebuilt, and the disk grows)

Try for 15 minutes before you open hint 1, and wait again before the next one.
./check.sh --hint 1 (or 2, 3) prints the same text.

## Hint 1

The check wants a second data disk on web-2, proof that its file survived a rebuild,
and a grown disk.

## Hint 2

Copy the first data volume and disk entry for web-2 and set its flag to true; save
the domain UUID and the proof text in before.txt before the rebuild; rebuild only the
VM and its OS disk.

## Hint 3

-replace=libvirt_volume.web_2_disk -replace=libvirt_domain.web_2; run sync after
writing the file; then blockresize to 2G and resize2fs.
