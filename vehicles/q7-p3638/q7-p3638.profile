# MHI2Q_ER_AUG22_P3638 / MU unknown (Audi Q7 4M, Virtual Cockpit)
# Temporary id q7-p3638: the MU number was never recorded, so mu<MU> cannot be
# used yet.  Rename to mu<MU> once probe reads it (docs/vehicles/README.md rule).
#
# Payload = the files of luka's vehicle-tested er-rgi-card (56f5c52, V3.7Fix6
# ER P3638 RGI CARD-NOLOGO), byte for byte:
#   libcarplay_altscreen.so  vehicles/q7-p3638/build_native.sh (patches 01 + 03)
#   libcarplay_rgi_meta.so   vehicles/q7-p3638/build_native.sh (patch 02)
#   carplay_hook-basevideo3.jar  vehicles/q7-p3638/package/ (build_hmi.sh needs
#                            the stock lsd classes; not rebuilt yet)
#   mirror / rgi renderer    vehicles/q7-p3638/package/, er-rgi-card release files
#
# NOT INSTALLABLE YET, on purpose:
# 1. No fp line.  The stock fingerprints of P3638 were never recorded and are
#    not invented here; with no fp line pick_profile never chooses this
#    profile, so install/check refuse.  Next visit: survey card
#    (build_package.py --survey), probe, then copy the sha256 of /ifs/lsd.jxe,
#    lsd.sh, libairplay.so, libnvss_video.so, dio_manager etc. from the report
#    into fp lines (same five as vehicles/mu1438 where they exist).
# 2. Nothing on /mnt/system (owner's rule, like vehicles/mu1438).  The Toolbox
#    installer edits four /mnt/system files; the plan for each, see
#    docs/vehicles/Audi-Q7-4M_MHI2Q-ER-AUG22-P3638.md section 7:
#    - pf.conf 6031 rule: dropped.  Without it the hook takes its runtime path
#      (p1404_private111_backend.c: static_rule_not_loaded -> ephemeral port +
#      exact-port pfctl rule, removed on close), which is what the car-tested
#      Fix4 packages did.  Optional later: a port the stock carplay0 rules
#      already pass (MHI2 patch 01 style), once probe brings stock pf.conf.
#    - dio_manager.json: no edit (ER P3638 has no RGI arrays; NO_ARRAYS).
#    - smartphone_integrator.json LD preload: replaced by a DT_NEEDED graft of
#      /mnt/app/eso/bin/apps/dio_manager (MHI2 mu1339 tt_patch_loader.py), put
#      last with old = stock sha.  Needs the stock binary from probe; one
#      slot, so the hook must dlopen libcarplay_rgi_meta.so (native patch).
#    - startup.sh autostart: replaced by the hook spawning
#      stream_supervisor.sh from the CarPlay parent (MHI2 cluster_supervisor
#      style; native patch).
#    Until then the files below would sit there unused.
# carplay_hook.jar is absent on a stock unit: the Toolbox installer treats it
# as project-owned (altscreen_install_transaction.sh, er-rgi-card) [inferred].
id q7-p3638
train MHI2Q_ER_AUG22_P3638
put libcarplay_altscreen.so 755 939b42a0f87e9b17e7040c87dfccbcb0ee0790871f3d0043306795a8d5dc6e6d absent /mnt/app/root/carplay-altscreen/lib/libcarplay_altscreen.so
put libcarplay_rgi_meta.so 755 e687060a932c717e50c198846caa3a1cdfef5f46cc0ea50eb37d0415c9134ab2 absent /mnt/app/root/carplay-altscreen/lib/libcarplay_rgi_meta.so
put maneuver_render 755 b451abce9397e61e95ac6944db63ca630b2a0a34c8ad0680bb661a0a8638349c absent /mnt/app/root/carplay-altscreen/bin/rgi/maneuver_render
put flag_atlas.rgba 644 b1985705eabcb0379bed9a5c0055694a4b3db7ac28cef29c57a9d7f2e619dd11 absent /mnt/app/root/carplay-altscreen/bin/rgi/flag_atlas.rgba
put rgi-BUILD_INFO.txt 644 ca8cafc00bf356cdbb1441e73252eeae48c8f62cc876c58ce00be7920d55553b absent /mnt/app/root/carplay-altscreen/bin/rgi/BUILD_INFO.txt
put rgi-SHA256SUMS 644 9f4c0a82ad6c676c3073fd2ab2f52f1dffbda9bf714a88dfd70023216ea78bad absent /mnt/app/root/carplay-altscreen/bin/rgi/SHA256SUMS
put carplay-alt111-mirror-display 755 8d4f973d5ca00cce5c6767ab4c9cbf78018c35e5da7e6e9bb49053698a8fc84c absent /mnt/app/root/carplay-altscreen/bin/mirror/carplay-alt111-mirror-display
put start_vehicle.sh 755 c895d03271f5ac011df43fe8604cd8ba0c9d4ed91ff15d67a7c9f0ab45ff4e63 absent /mnt/app/root/carplay-altscreen/bin/mirror/start_vehicle.sh
put stop_vehicle.sh 755 36d8ce02e0e49bfdee709b39a2f405d806b21ceb179e048f70d3faeada400787 absent /mnt/app/root/carplay-altscreen/bin/mirror/stop_vehicle.sh
put stream_supervisor.sh 755 385746b01b2964759bceaba669047f9c1ecb13f0f515b1942ba14902292c83aa absent /mnt/app/root/carplay-altscreen/bin/mirror/stream_supervisor.sh
put rgi_supervisor.sh 755 d8579c4b8772c5ac18365b43540a5bd2599a4eae6f06bdb5224407183cd10d4b absent /mnt/app/root/carplay-altscreen/bin/mirror/rgi_supervisor.sh
put mirror-BUILD_INFO.txt 644 9df30c382ee5e036ea40cb1be67af6133245ce6914d0583493604220bcfa9e87 absent /mnt/app/root/carplay-altscreen/bin/mirror/BUILD_INFO.txt
put mirror-SHA256SUMS 644 d144bf9ebb12c6fda0b5f84dc831df945bc1045b2403f19e9f724304da790eca absent /mnt/app/root/carplay-altscreen/bin/mirror/SHA256SUMS
put LICENSE.MMI-MIRROR 644 436a6d536138f203ac333858cff92a568be62797752b3adb94bcaa0f6ffe7ef6 absent /mnt/app/root/carplay-altscreen/bin/mirror/LICENSE.MMI-MIRROR
put hmi-BUILD_INFO.txt 644 e38076b1c7f04286aa128a23bbfc54cf5ba8b739532cf9f60a5732cd3c348cc9 absent /mnt/app/root/carplay-altscreen/state/hmi-build-info.txt
put carplay_hook-basevideo3.jar 644 893d175c3caeaacb8f388c907f141307f24308948856b5c991c3f8fa9c54f029 absent /mnt/app/eso/hmi/lsd/jars/carplay_hook.jar
note Restart the MMI while parked, then test CarPlay on the Virtual Cockpit.
