#include <stdint.h>
#include <stdio.h>
#include <pthread.h>

extern void *makeRegister(void);
extern void exercise(void *);
extern int32_t verify(void *);
extern int32_t exerciseAll(void);

static void *worker(void *state) {
    exercise(state);
    return NULL;
}

int main(void) {
    pthread_t workers[4];
    void *state = makeRegister();
    for (int i = 0; i < 4; ++i)
        if (pthread_create(&workers[i], NULL, worker, state)) return 2;
    for (int i = 0; i < 4; ++i)
        if (pthread_join(workers[i], NULL)) return 3;
    if (verify(state)) return 4;
    int32_t step = exerciseAll();
    if (step) { printf("atomic values failed at step %d\n", step); return 5; }
    puts("Atomic and mutex tests passed with four workers and 40000 updates");
    return 0;
}
