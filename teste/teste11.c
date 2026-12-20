/*soma de 1 ate n*/
void main(void) {
    int n;
    int s;
    n = input();
    s = 0;
    while (n > 0) {
        s = s + n;
        n = n - 1;
    }
    output(s);
}