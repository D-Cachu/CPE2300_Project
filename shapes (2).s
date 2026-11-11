.equ FB,      0x20000000
.equ PRESENT, 0x21001008
.equ CLEAR,   0x2100100c
.equ W,       160
.equ H,       120

.equ DEV,     0x40000000
.equ KEY,     0x28

.text
main:
    li s0, DEV          # device base address
    li s1, 72           # player rectangle x
    li s2, 105          # player rectangle y / dome baseline

    li s3, 72          # enemy x
    li s4, 1           # enemy velocity: starts moving right
    li s5, 0   
    j draw_frame        # draw the player once before input

game_loop:
    # Enemy moves one pixel every 4 frames
    addi s5, s5, 2
    li t1, 4
    blt s5, t1, read_key

    li s5, 0
    add s3, s3, s4       # enemy_x = enemy_x + enemy_velocity

    # Bounce from left edge
    bgez s3, enemy_check_right
    li s3, 0
    li s4, 1             # start moving right
    j read_key

enemy_check_right:
    # Rightmost valid x for a 16-pixel-wide enemy
    li t1, 144
    ble s3, t1, read_key
    li s3, 144
    li s4, -1            # start moving left

read_key:
    lw t0, KEY(s0)

    # Left arrow
    li t1, 37
    beq t0, t1, move_left

    # Right arrow
    li t1, 39
    beq t0, t1, move_right

    j draw_frame

move_left:
    beqz s1, draw_frame
    addi s1, s1, -1
    j draw_frame

move_right:
    li t1, 144
    bge s1, t1, draw_frame
    addi s1, s1, 1
    j draw_frame

draw_frame:
    # Clear previous frame to black
    li t0, CLEAR
    li t1, 0
    sw t1, 0(t0)

    # Draw rectangle at current player position
    mv a0, s1
    mv a1, s2
    li a2, 17
    li a3, 5
    li a4, 3
    call fill_rect

    # Draw the dome on top of that rectangle
    addi a0, s1, 8     # dome center x
    mv a1, s2           # dome baseline y
    li a2, 3           # radius
    li a3, 3           # blue
    call fill_top_semicircle

    mv a0, s3       # enemy x
    li a1, 10          # enemy y: top of screen
    li a2, 16         # width
    li a3, 6          # height
    li a4, 2    # red
    call fill_rect

    # Show the completed frame
    li t0, PRESENT
    sw t0, 0(t0)

    j game_loop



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