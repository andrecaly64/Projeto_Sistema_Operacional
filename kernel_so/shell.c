int hd_read(int addr) {
    poke(1010, addr);
    return peek(1011);
}

void hd_write(int addr, int val) {
    poke(1010, addr);
    poke(1011, val);
}

int find_slot(int target) {
    int i;
    int b;
    i = 0;
    while (i < 10) {
        b = i * 6;
        if (hd_read(b) == target) {
            return b;
        }
        i = i + 1;
    }
    return 99;
}

void main(void) {
    int cmd;
    int a1;
    int a2;
    int b;
    int i;
    int sec;

    cmd = 1;
    while (1 == 1) {
        poke(1012, 0);
        cmd = input1();
        poke(1012, cmd);

        if (cmd == 1) {
            i = 0;
            while (i < 10) {
                sec = hd_read(i * 6);
                if (sec != 0) {
                    output(sec);
                    a1 = input1();
                }
                i = i + 1;
            }
        }

        if (cmd == 2) {
            a1 = input1();
            b = find_slot(0);
            if (b != 99) {
                hd_write(b, a1);
            }
        }

        if (cmd == 3) {
            a1 = input1();
            if (a1 != 0) {
                b = find_slot(a1);
                if (b != 99) {
                    a2 = input1();
                    hd_write(b, a2);
                }
            }
        }

        if (cmd == 4) {
            a1 = input1();
            if (a1 != 0) {
                b = find_slot(a1);
                if (b != 99) {
                    hd_write(b, 0);
                }
            }
        }

        if (cmd == 5) {
            a1 = input1();
            if (a1 != 0) {
                b = find_slot(a1);
                if (b != 99) {
                    a2 = sysexec(b, 0);
                    output(a2);
                }
            }
        }
    }
}