// Asks the kernel to decrypt the first pages of an App Store binary, without starting the app.
// Usage: fairplay-pages <thin arm64 Mach-O with its SC_Info beside it>
// Tells which FairPlay file formats the running fairplayd and kernel can open. Writes nothing.
#include <errno.h>
#include <fcntl.h>
#include <mach-o/loader.h>
#include <setjmp.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

extern int mremap_encrypted(void *, size_t, uint32_t, uint32_t, uint32_t);

static sigjmp_buf fault;
static void onFault(int s) { siglongjmp(fault, s); }

static unsigned returns(const uint32_t *p, size_t bytes) {
    unsigned n = 0;
    for (size_t i = 0; i < bytes / 4; i++) n += p[i] == 0xd65f03c0;
    return n;
}

int main(int argc, char **argv) {
    if (argc != 2) return fprintf(stderr, "usage: %s <binary>\n", argv[0]), 2;
    int fd = open(argv[1], O_RDONLY);
    struct stat st;
    if (fd < 0 || fstat(fd, &st)) return perror("open"), 2;
    uint8_t *file = mmap(NULL, st.st_size, PROT_READ, MAP_PRIVATE, fd, 0);
    if (file == MAP_FAILED) return perror("mmap"), 2;
    struct mach_header_64 *h = (void *)file;
    if (h->magic != MH_MAGIC_64) return fprintf(stderr, "not a thin 64-bit Mach-O\n"), 2;
    struct encryption_info_command_64 *e = NULL;
    struct linkedit_data_command *sig = NULL;
    uint8_t *c = (uint8_t *)(h + 1);
    for (uint32_t i = 0; i < h->ncmds; i++, c += ((struct load_command *)c)->cmdsize) {
        if (((struct load_command *)c)->cmd == LC_ENCRYPTION_INFO_64) e = (void *)c;
        if (((struct load_command *)c)->cmd == LC_CODE_SIGNATURE) sig = (void *)c;
    }
    if (!e || !e->cryptid) return printf("not encrypted\n"), 3;

    // The kernel maps code only from files whose signature it has been told of, as dyld does.
    fsignatures_t fs = { .fs_file_start = 0, .fs_blob_start = (void *)(uintptr_t)(sig ? sig->dataoff : 0), .fs_blob_size = sig ? sig->datasize : 0 };
    if (sig && fcntl(fd, F_ADDFILESIGS_RETURN, &fs) == -1) perror("signature");

    size_t size = e->cryptsize < 0x100000 ? e->cryptsize & ~0x3fffu : 0x100000;
    printf("cryptid %u, looking at %zu bytes, %u returns before\n", e->cryptid, size, returns((void *)(file + e->cryptoff), size));
    void *p = mmap(NULL, size, PROT_READ | PROT_EXEC, MAP_PRIVATE, fd, e->cryptoff);
    if (p == MAP_FAILED) return perror("mmap exec"), 2;
    if (mremap_encrypted(p, size, e->cryptid, h->cputype, h->cpusubtype)) return printf("FAILED to open: %s\n", strerror(errno)), 1;
    signal(SIGBUS, onFault);
    signal(SIGSEGV, onFault);
    int s = sigsetjmp(fault, 1);
    if (s) return printf("FAILED to read: signal %d\n", s), 1;
    unsigned n = returns(p, size);
    int same = !memcmp(p, file + e->cryptoff, size);
    printf("%s: %u returns after\n", same ? "FAILED, unchanged" : n > 100 ? "DECRYPTED" : "CHANGED but does not look like code", n);
    return same || n <= 100;
}
