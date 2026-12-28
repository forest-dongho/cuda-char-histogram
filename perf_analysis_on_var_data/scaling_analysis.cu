

#include <cuda_runtime.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include <string.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <unistd.h>
#include <sys/stat.h>
#include <sys/types.h>
#define BIN_DIM 256
#define BUFFERSIZE 4096


// Function to check CUDA errors
#define CHECK(call) \
{ \
    const cudaError_t error = call; \
    if (error != cudaSuccess) \
    { \
        printf("Error: %s:%d, ", __FILE__, __LINE__); \
        printf("code: %d, reason: %s\n", error, cudaGetErrorString(error)); \
        exit(1); \
    } \
}

// Function to measure time in seconds
double cpuSecond() {
    struct timespec ts;
    timespec_get(&ts, TIME_UTC);
    return ((double)ts.tv_sec + (double)ts.tv_nsec * 1.e-9);
}


// Check if CPU and GPU results match
void checkResult(unsigned long long *hostRef, unsigned long long *gpuRef, const int size) {
    bool match = 1;
    for (int i = 0; i < size; i++) {
        if ((hostRef[i] - gpuRef[i]) != 0) {
            match = 0;
            printf("Arrays do not match!\n");
            printf("host %llu gpu %llu at current %d\n", hostRef[i], gpuRef[i], i);
            
        }
    }
    if (match) printf("Verification successfull: GPU results match CPU result!\n\n");
}

// Kernel
__global__ void countCharOnGPU(char *file, unsigned long long *bin, long int size){
    unsigned long long ix = threadIdx.x + (unsigned long long)blockIdx.x * blockDim.x; 
    unsigned long long stride = (unsigned long long)blockDim.x * gridDim.x;
   
    __shared__ unsigned int local_bin[BIN_DIM];

    local_bin[threadIdx.x] = 0;
    __syncthreads();

    for (unsigned long long idx = ix; idx < size; idx += stride){
        atomicAdd(&local_bin[(unsigned char)file[idx]], 1U);  
    } 
    __syncthreads();

    atomicAdd(&bin[threadIdx.x], (unsigned long long)local_bin[threadIdx.x]); 
    
}

// Host function for char histogram
void countCharOnCPU(char *file, unsigned long long  *bin, long int size) {
  for (long int i = 0; i < size; i++) {  
      bin[(unsigned char)file[i]]++;
  }
}


int main(int argc, char **argv) {

    int fptr;
    char buffer[BUFFERSIZE];
    char filename[BUFFERSIZE];

    long int file_size ;
    char *file_host;
    unsigned long long *gpuRef, *hostRef;
    int nread;
    long int index;
    double iStart, tCPU, tH2D, tKernel, tD2H;


    
    if(argc < 2){
        printf("Usage: %s <file_name>\n", argv[0]);
        return 1;
    }
    strcpy(filename, argv[1]);

    struct stat info;
    if (stat(filename, &info) != 0) {
        perror("stat() error");
        return 1;
    }
    else file_size = (long int) info.st_size;


    printf("%s starting...\n", argv[0]);

    // Set CUDA device
    int dev = 0;
    cudaDeviceProp deviceProp;
    CHECK(cudaGetDeviceProperties(&deviceProp, dev));
    printf("Using Device %d: %s\n", dev, deviceProp.name);
    CHECK(cudaSetDevice(dev));



    // Kernel launched with 256 threads per block 
    
    int block_dim_x = 256;
    //int block_dim_y = atoi(argv[2]);


    fptr = open(filename, O_RDONLY);

    if(fptr < 0) {
        perror("File open not successful");
        exit(2);
    }

    // Pinned memory 
    CHECK(cudaMallocHost((void **)&file_host, file_size));
   
    
  
    //file_host = (char *)malloc(file_size * sizeof(char));
    gpuRef = (unsigned long long *)malloc(BIN_DIM*sizeof(unsigned long long));
    hostRef = (unsigned long long *)malloc(BIN_DIM*sizeof(unsigned long long));

    memset(gpuRef, 0, BIN_DIM * sizeof(unsigned long long));
    memset(hostRef, 0, BIN_DIM * sizeof(unsigned long long));

    index = 0;
    while ((nread = read(fptr, buffer, BUFFERSIZE)) > 0) {
        if (nread < 0) {
            perror("Error reading file");
            exit(3);
        }
        for (int i = 0; i < nread; i++) {
            file_host[index] = buffer[i];
            index++;
        }
    }

    close(fptr);

    // Allocate device memory
    printf("Memory allocated!");
    unsigned long long *d_bin;
    char *d_file;
    CHECK(cudaMalloc((void **)&d_bin, BIN_DIM*sizeof(unsigned long long)));
    CHECK(cudaMalloc((void **)&d_file, file_size * sizeof(char)));

    CHECK(cudaMemset(d_bin, 0, BIN_DIM * sizeof(unsigned long long)));

    iStart = cpuSecond();
    CHECK(cudaMemcpy(d_file, file_host, file_size * sizeof(char), cudaMemcpyHostToDevice));
    tH2D = cpuSecond() - iStart;
   

    // Define grid and block dimensions 
    dim3 block, grid;
    block = dim3(block_dim_x);
    long int numBlocks = (file_size + block.x - 1) / block.x;
    long int maxBlocks = deviceProp.multiProcessorCount * 32;
    if (numBlocks > maxBlocks) numBlocks = maxBlocks;
    grid = dim3(numBlocks);

    //Lauch CPU function
    iStart = cpuSecond();
    countCharOnCPU(file_host, hostRef,file_size); 
    tCPU = cpuSecond() - iStart;
    

    // Launch kernel
    iStart = cpuSecond();
    countCharOnGPU<<<grid, block>>>(d_file, d_bin, file_size);
    CHECK(cudaDeviceSynchronize());
    tKernel = cpuSecond() - iStart;
    

    // Copy kernel result from device to host
    iStart = cpuSecond();
    CHECK(cudaMemcpy(gpuRef, d_bin, BIN_DIM*sizeof(unsigned long long), cudaMemcpyDeviceToHost));
    tD2H = cpuSecond() - iStart;

    // Check result
    checkResult(hostRef, gpuRef, BIN_DIM);

    // Print timings in CSV format for the script
    printf("CSV,%ld,%.6f,%.6f,%.6f,%.6f\n", file_size, tCPU, tH2D, tKernel, tD2H);

    // Free device memory
    CHECK(cudaFree(d_bin));
    CHECK(cudaFree(d_file));


    // Free host memory
    //free(file_host);
    // Free della memoria Pinned
    CHECK(cudaFreeHost(file_host));
    free(gpuRef);
    free(hostRef);

    // Reset CUDA device
    CHECK(cudaDeviceReset()); 

    return 0;

}