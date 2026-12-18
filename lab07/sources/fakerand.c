/* fakerand.so - подмена rand() через LD_PRELOAD: всегда одно и то же значение. */
int rand(void)
{
    return 42;
}
