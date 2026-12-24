-- static/ ships as a formatted UFS370 image, because a UFS disk cannot travel
-- any of the ways the rest of the package does: SMP has no element type for a
-- DSORG=PS/RECFM=U image and must never touch site content, and TSO RECEIVE
-- allocates its own target and refuses to merge into an existing dataset -- a
-- first-install-only transport for something that gets updated.  The operator
-- uploads the image with IND$FILE instead; docs/installation.md carries the
-- procedure.
--
-- There is deliberately no codepage handling here.  http_send_file()
-- translates UFS files with the hard-coded IBM-1047 table, independent of the
-- CODEPAGE= setting (src/httpfile.c), and IBM-1047 is what `ufsd-utils cp`
-- writes -- measured byte for byte over the whole file, UTF-8 sequences
-- included.  Only 0x85 and 0xF7 fail to round-trip, so a text file must avoid
-- characters whose UTF-8 encoding contains them.
--
-- The image is disk format 2 (UFS1), the only format UFSD 2.0 mounts; UFSD
-- refuses a format 1 disk.  `ufsd-utils create` writes format 2 from release
-- 2.0.0 on, and that is why the pin in mbt.toml must not go below it: an older
-- ufsd-utils writes format 1 and the image no UFSD 2.0 will mount.
--
-- The task is written out here and does not use mbt-ufs's ufs.webroot, because
-- the plugin (0.1.0) always passes --owner and --group to `create`, and format
-- 2 refuses both: it stores a numeric uid and gid, and the root directory gets
-- 0 and 0.  Owner and group are metadata either way: UFSD enforces the MOUNT's
-- OWNER(), not the inode owner.  They are left at their defaults, so a release
-- artifact does not carry whatever userid happened to build it.
--
-- 1M is 256 blocks of 4096.  Format 2 sizes its inodes with one per 8192 bytes
-- of the volume, which is 128 for this image, 125 of them free; a larger image
-- buys space, and files in proportion.  Built before `mbt package` and
-- `mbt dist`, which put it into the archive.
mbt.task {
  name        = "webroot",
  description = "UFS image build/webroot/httpd-webroot.img (disk format 2), from static/",
  before      = { "package", "dist" },
  inputs      = { "static" },
  outputs     = { "build/webroot/httpd-webroot.img" },
  run = function(ctx)
    local ufs, img = ctx.tool("ufsd-utils"), ctx.out[1]
    ctx.exec { ufs, "create", img, "--format", "2", "--size", "1M", "--blksize", "4096" }
    ctx.exec { ufs, "cp", "-r", "static/", img .. ":/" }
  end,
}
