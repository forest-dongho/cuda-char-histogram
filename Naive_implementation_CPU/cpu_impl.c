#include <stdio.h>
#include <string.h>
#include <fcntl.h>
#include <unistd.h>
#include <stdlib.h>
#include <time.h>
#include <sys/stat.h>

#define BUFFERSIZE 4096

double cpuSecond() {
    struct timespec ts;
    timespec_get(&ts, TIME_UTC);
    return ((double)ts.tv_sec + (double)ts.tv_nsec * 1.e-9);
}

int main(int argc, char **argv) {
    if (argc < 2) {
        printf("Usage: %s <file_name>\n", argv[0]);
        return 1;
    }

    char *filename = argv[1];
    struct stat info;
    if (stat(filename, &info) != 0) {
        perror("stat() error");
        return 1;
    }
    long int file_size = (long int)info.st_size;

    char *file_host = (char *)malloc(file_size * sizeof(char));
    if (!file_host) {
        perror("malloc error");
        return 1;
    }

    int fptr = open(filename, O_RDONLY);
    if (fptr < 0) {
        perror("File open not successful");
        free(file_host);
        exit(2);
    }

    char buffer[BUFFERSIZE];
    int nread;
    long int index = 0;

    while ((nread = read(fptr, buffer, BUFFERSIZE)) > 0) {
        memcpy(file_host + index, buffer, nread);
        index += nread;
    }

    if (nread < 0) {
        perror("Error reading file");
        close(fptr);
        free(file_host);
        exit(3);
    }
    close(fptr);

    unsigned long long bin[256] = {0};

    
    double iStart = cpuSecond();
    for (long int i = 0; i < file_size; i++) {
        bin[(unsigned char)file_host[i]]++;
    }
    double iElaps = cpuSecond() - iStart;

    for (int i = 0; i < 256; i++) {
        if (bin[i] > 0) {
            if (i >= 32 && i <= 126) {
                printf("'%c' (ASCII %d): %llu\n", i, i, bin[i]);
            } else {
                printf("ASCII %d (Control Char): %llu\n", i, bin[i]);
            }
        }
    }

    printf("\nCount characters time elapsed %f sec\n", iElaps);
    printf("The number of characters read is %ld.\n", file_size);

    free(file_host);
    return 0;
}