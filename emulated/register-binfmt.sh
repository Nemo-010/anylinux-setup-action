#!/bin/sh
set -eu
# registers the qemu binfmt handlers the foreign arch containers need
# docker/setup-qemu-action is not used, it ships no ppc64 (big endian) handler
# the stock qemu entries require zero ELF pad bytes, uruntime stamps AI there
# so AppImages would fail to exec, these entries ignore osabi, pad and e_type
sudo apt-get update
# newer Ubuntu releases (resolute) turned qemu-user-static into a virtual package
# provided by qemu-user-binfmt, which depends on the now static qemu-user
sudo apt-get install -y --no-install-recommends qemu-user-static ||
	sudo apt-get install -y --no-install-recommends qemu-user-binfmt

if [ ! -e /proc/sys/fs/binfmt_misc/register ]; then
	sudo mount -t binfmt_misc binfmt_misc /proc/sys/fs/binfmt_misc
fi

# the interpreter must be a static binary, it is opened by the kernel (F flag)
# and then runs inside the container where the host libraries do not exist
# 24.04 ships it as qemu-binfmt/<arch>-binfmt-P, resolute as /usr/bin/qemu-<arch>
find_interpreter() {
	for _i in \
		"/usr/libexec/qemu-binfmt/$1-binfmt-P" \
		"/usr/bin/qemu-$1-static" \
		"/usr/bin/qemu-$1"
	do
		if [ -x "$_i" ]; then
			echo "$_i"
			return 0
		fi
	done
	>&2 echo "ERROR: no qemu user emulator found for '$1'"
	return 1
}

register() {
	_interp=$(find_interpreter "$1")
	sudo sh -c "echo -1 > /proc/sys/fs/binfmt_misc/qemu-$1" 2>/dev/null || true
	printf ':qemu-%s:M::%s:%s:%s:OPF\n' "$1" "$2" "$3" "$_interp" |
		sudo tee /proc/sys/fs/binfmt_misc/register
}
#                                     magic (e_machine last)                                 mask
register aarch64     '\x7f\x45\x4c\x46\x02\x01\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\xb7\x00' '\xff\xff\xff\xff\xff\xff\xff\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\xff\xff'
register riscv64     '\x7f\x45\x4c\x46\x02\x01\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\xf3\x00' '\xff\xff\xff\xff\xff\xff\xff\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\xff\xff'
register loongarch64 '\x7f\x45\x4c\x46\x02\x01\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x02\x01' '\xff\xff\xff\xff\xff\xff\xff\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\xff\xff'
register ppc64       '\x7f\x45\x4c\x46\x02\x02\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x15' '\xff\xff\xff\xff\xff\xff\xff\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\xff\xff'
register ppc64le     '\x7f\x45\x4c\x46\x02\x01\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x15\x00' '\xff\xff\xff\xff\xff\xff\xff\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\xff\xff'
