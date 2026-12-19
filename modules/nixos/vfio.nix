# VFIO GPU Passthrough (RX 7900 XTX 0000:03:00.0 + HDMI Audio 0000:03:00.1)
# Host Wayland session stays alive on Ryzen 9 9950X3D Granite Ridge iGPU (0000:7b:00.0).
# Also provides `vfio-vm` helper for one-command dynamic GPU bind/unbind without reboot.
{pkgs, ...}: let
  vfioVmHelper = pkgs.writeShellApplication {
    name = "vfio-vm";
    runtimeInputs = with pkgs; [libvirt pciutils coreutils];
    text = ''
      GPU="0000:03:00.0"
      AUDIO="0000:03:00.1"
      case "''${1:-status}" in
        status)
          lspci -nnk -s 03:00
          echo "--- VMs ---"
          virsh --connect qemu:///system list --all
          ;;
        bind)
          echo "Binding RX 7900 XTX ($GPU, $AUDIO) to vfio-pci (requires sudo)..."
          sudo modprobe vfio-pci
          sudo virsh nodedev-detach pci_0000_03_00_0
          sudo virsh nodedev-detach pci_0000_03_00_1
          lspci -nnk -s 03:00
          ;;
        unbind)
          echo "Returning RX 7900 XTX ($GPU, $AUDIO) to amdgpu (requires sudo)..."
          sudo virsh nodedev-reattach pci_0000_03_00_1
          sudo virsh nodedev-reattach pci_0000_03_00_0
          lspci -nnk -s 03:00
          ;;
        *)
          echo "Usage: vfio-vm {status|bind|unbind}" >&2
          exit 1
          ;;
      esac
    '';
  };
in {
  boot.kernelParams = [
    "amd_iommu=on"
    "iommu=pt"
  ];

  virtualisation.libvirtd = {
    enable = true;
    qemu = {
      package = pkgs.qemu_kvm;
      runAsRoot = true;
      swtpm.enable = true;
    };
  };

  programs.virt-manager.enable = true;

  environment.systemPackages = with pkgs; [
    virt-viewer
    looking-glass-client
    vfioVmHelper
  ];
}
