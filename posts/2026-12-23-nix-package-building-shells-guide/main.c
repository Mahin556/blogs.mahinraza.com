// main.c
#include <stdio.h>
#include <zlib.h>

int main(void) {
    printf("Compiled cleanly with Nix! zlib version: %s\n", zlibVersion());
    return 0;
}
