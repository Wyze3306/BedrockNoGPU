// QEMU linux-user reports AArch64's kernel O_LARGEFILE bit (0x20000).
// The launcher's Android flag translator rejects that bit. AArch64 uses
// 64-bit file offsets intrinsically, so omit the redundant bit from F_GETFL.
    .text
    .global fcntl
    .type fcntl, %function
fcntl:
    cmp w1, #3                  // F_GETFL
    b.eq .Lget_flags
    b fcntl64                   // Preserve arguments for all other requests.
.Lget_flags:
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    bl fcntl64
    tbnz w0, #31, .Ldone       // Preserve errors and errno.
    bic w0, w0, #0x20000
.Ldone:
    ldp x29, x30, [sp], #16
    ret
    .size fcntl, .-fcntl
    .section .note.GNU-stack,"",%progbits
