/* MPI check used by verify.sh. Every rank prints its host, then an
 * allreduce shows the ranks can exchange data across nodes.
 * Build: mpicc -O1 -o mpi_hello mpi_hello.c */
#include <mpi.h>
#include <stdio.h>
#include <unistd.h>

int main(int argc, char **argv)
{
    int rank, size, sum = 0;
    char host[256] = "unknown";

    MPI_Init(&argc, &argv);
    MPI_Comm_rank(MPI_COMM_WORLD, &rank);
    MPI_Comm_size(MPI_COMM_WORLD, &size);
    gethostname(host, sizeof host - 1);
    printf("rank %d of %d on %s\n", rank, size, host);
    fflush(stdout);

    MPI_Allreduce(&rank, &sum, 1, MPI_INT, MPI_SUM, MPI_COMM_WORLD);
    if (rank == 0) {
        int expected = size * (size - 1) / 2;
        printf("allreduce %s sum=%d expected=%d\n",
               sum == expected ? "ok" : "BAD", sum, expected);
    }
    MPI_Finalize();
    return 0;
}
