/* Tells valgrind that memory is secret (undefined) or public again (defined). Without valgrind these do nothing. */
#include <stddef.h>
#include <valgrind/memcheck.h>

void markSecret(void *p, size_t n) { (void)VALGRIND_MAKE_MEM_UNDEFINED(p, n); }
void markPublic(void *p, size_t n) { (void)VALGRIND_MAKE_MEM_DEFINED(p, n); }
