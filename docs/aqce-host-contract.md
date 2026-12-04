# AQCE host integration contract

XanMod unified-kernel is a Linux kernel build/distribution project, not a quantum-computing provider. Its AQCE integration is limited to verified host/kernel compatibility metadata that LKF/LKM may consume when planning local simulator use.

- Do not add provider SDKs, quantum credentials, QPU submission clients, billing code or a second scheduler.
- Do not claim kernel-level quantum acceleration or QPU access based on CPU/GPU presence.
- Any CPU/GPU flags must be evidence-backed, architecture-specific and tied to the exact kernel configuration/build.
- Local simulator selection remains optional userspace functionality.
- Remote provider capabilities come from the provider adapter, not the kernel build.

No kernel configuration, build, package, release, installation or host change is authorized by this integration note.
