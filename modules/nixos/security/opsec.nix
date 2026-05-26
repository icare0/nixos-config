{
  config,
  lib,
  pkgs,
  ...
}: {
  options.dc-tec.security.opsec = {
    enable = lib.mkEnableOption "OpSec and Pentesting hardening tools";
  };

  config = lib.mkIf config.dc-tec.security.opsec.enable {
    # 1. Kernel Hardening
    boot.kernelPackages = pkgs.linuxPackages_hardened;

    # AppArmor for process isolation
    security.apparmor.enable = true;

    # 3. USBGuard to protect against malicious USB devices
    services.usbguard.enable = true;

    # 4. Network Anonymization (MAC Randomization)
    networking.networkmanager.wifi.macAddress = "random";
    networking.networkmanager.ethernet.macAddress = "random";

    # 5. Base pentesting packages (can be expanded in devShells or per-user config)
    environment.systemPackages = with pkgs; [
      nmap
      wireshark
      metasploit
      tcpdump
    ];
  };
}
