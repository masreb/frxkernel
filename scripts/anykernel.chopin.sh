### AnyKernel3 Ramdisk Mod Script
## FRX Universal Kernel — Chopin (EXPERIMENTAL TEST CANDIDATE)
## Based on osm0sis/AnyKernel3

### AnyKernel setup
# global properties
properties() { '
kernel.string=__KERNEL_STRING__
do.devicecheck=1
do.modules=0
do.systemless=1
do.cleanup=1
do.cleanuponabort=0
device.name1=chopin
device.name2=chopin_global
device.name3=chopin_in
device.name4=POCO X3 GT
device.name5=Redmi Note 10 Pro 5G
supported.versions=
supported.patchlevels=
supported.vendorpatchlevels=
'; } # end properties

### AnyKernel install
# boot shell variables (strictly chopin boot partition only; never touch vbmeta/dtbo/super/userdata)
BLOCK=boot;
IS_SLOT_DEVICE=auto;
RAMDISK_COMPRESSION=auto;
PATCH_VBMETA_FLAG=0;

# import functions/variables and setup patching - see for reference (DO NOT REMOVE)
. tools/ak3-core.sh;

# boot install: preserve original ramdisk, boot header params, and existing DTB layout
split_boot;
flash_boot;
## end boot install
