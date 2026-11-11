# Black background, one blue player rectangle, one green enemy rectangle

.equ FB,      0x20000000
.equ PRESENT, 0x21001008
.equ CLEAR,   0x2100100c
.equ W,       160

.text
main:
    # Palette color 0 = black
    li t0, CLEAR
    li t1, 0
    sw t1, 0(t0)

    # Blue player rectangle
    # x=72, y=105, width=16, height=6
    li a0, 72
    li a1, 105
    li a2, 16
    li a3, 5
    li a4, 3          # palette index 4 = blue
    call fill_rect

    li a0, 80         # center x
    li a1, 105        # flat bottom of dome / top of rectangle
    li a2, 3          # radius
    li a3, 3         # color: blue
    call fill_top_semicircle


    # Show completed frame
    li t0, PRESENT
    sw t0, 0(t0)

    li a7, 10
    ecall


# fill_rect(a0=x, a1=y, a2=width, a3=height, a4=color)
fill_rect:
    mv t0, a1             # current y
    add t4, a1, a3        # ending y

row_loop:
    bge t0, t4, rect_done

    mv t1, a0             # current x
    add t5, a0, a2        # ending x

column_loop:
    bge t1, t5, next_row

    # Address = FB + y*160 + x
    li t2, W
    mul t2, t0, t2
    add t2, t2, t1
    li t3, FB
    add t2, t2, t3

    sb a4, 0(t2)          # draw one pixel

    addi t1, t1, 1
    j column_loop

next_row:
    addi t0, t0, 1
    j row_loop

rect_done:
    ret

fill_top_semicircle:
    # Start at the top of the circle: y = center_y - radius
    sub t0, a1, a2

    # End one row after center_y, so center_y itself is included
    addi a4, a1, 1

    # r^2
    mul t6, a2, a2

semi_row_loop:
    bge t0, a4, semi_done     # stop once y > center_y

    # dy^2 = (y - center_y)^2
    sub t2, t0, a1
    mul t2, t2, t2

    # Start each row at x = center_x - radius
    sub t1, a0, a2

    # End x is exclusive: center_x + radius
    add t5, a0, a2

semi_column_loop:
    bge t1, t5, semi_next_row

    # dx^2 = (x - center_x)^2
    sub t3, t1, a0
    mul t3, t3, t3

    # Check whether dx^2 + dy^2 <= r^2
    add t4, t3, t2
    blt t6, t4, semi_skip_pixel   # outside circle: do not draw

    # Address = FB + y*160 + x
    li t3, W
    mul t3, t0, t3
    add t3, t3, t1
    li t4, FB
    add t3, t3, t4

    sb a3, 0(t3)                  # draw this pixel

semi_skip_pixel:
    addi t1, t1, 1
    j semi_column_loop

semi_next_row:
    addi t0, t0, 1
    j semi_row_loop

semi_done:
    ret