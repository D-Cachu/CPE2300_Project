.equ FB,      0x20000000
.equ PRESENT, 0x21001008
.equ CLEAR,   0x2100100c
.equ W,       128
.equ H,       120

.equ DEV,     0x40000000
.equ KEY,     0x28

.equ ENEMY_COLOR, 2   # enemy color (change this number if it is not red)
.equ BOX_COLOR,   7   # box color (change this number if it is not purple)
.equ FILL_COLOR,  3   # color inside the box (3 = green)

.text

#click on screen and use arrows to move player sprite


main:
    li s0, DEV          # device base address starting adress for simulators input/outputs
    li s1, 56           # player rectangle x (centered on a 128-wide screen)
    li s2, 105          # player rectangle y / dome baseline
    li s3, 0            # checks weather the projectile is active, 1 is yes and 0 is no
    li s4, 0            # x position of projectile
    li s5, 0            # y position of projectile 
    li s6, 31           # enemy alive flags, one bit per enemy (bit 0 = leftmost ... bit 4 = rightmost), 31 means all five alive, 0 means all dead
    li s7, 24           # enemy formation starts at x = 24 (x of the leftmost enemy)
    li s8, 1            # enemy starts moving right (1 means right, -1 means left)
    li s9, 0            # respawn countdown
    # s10 and s11 are used as loop counter / current enemy x in the enemy loops

    j draw_frame        # draw the player once before input

game_loop:
    # t0 = currently held key, or 0 if no key is held
    lw t0, KEY(s0)   # assigns t0 to right or left arrow

    # left arrow = left
    li t1, 37    # ascii for left arrow
    beq t0, t1, move_left    # if branch is equal to left arrow goes to move left

    # right arrow = right
    li t1, 39  # ascii for right arrow
    beq t0, t1, move_right   # if branch is equal to right arrow goes to move right

    li t1, 32 # ascii for space bar 
    beq t0, t1, fire # if  space bar is held down, it will jump to fire
    j draw_frame

move_left:
    beqz s1, draw_frame
    addi s1, s1, -1   #s1 is the x pos of the player
    j draw_frame

move_right:
    li t1, 111          # 128 - 17 (player is 17 wide)
    bge s1, t1, draw_frame
    addi s1, s1, 1
    j draw_frame
fire:
    bnez s3, draw_frame    # checks to make sure only one shot can exist

    li s3, 1               # activate the projectile
    addi s4, s1, 8         # start at the horizontal center of the player
    addi s5, s2, -4        # start just above the dome

    j draw_frame
draw_frame:
    #Check to see if there needs to be a wait to respawm
    beqz s6, enemy_respawn_wait

    #Move the enemy formation one pixel in its current direction.
    add s7, s7, s8

    #Reverse direction when it gets to the end
    blez s7, enemy_turn_right

    #The formation is 79 pixels wide (5 enemies, 7 wide, spaced 18 apart), so x = 49 is its rightmost position on a 128-pixel-wide screen.
    li t0, 49
    bge s7, t0, enemy_turn_left

    j enemy_updated

enemy_turn_right:
    li s7, 0           #stop the enemy at the left edge 
    li s8, 1           #switch directions and move right on future frames
    j enemy_updated

enemy_turn_left:
    li s7, 49          #stop the enemy at the right edge
    li s8, -1          #switch directions and move left on future frames
    j enemy_updated

enemy_respawn_wait:
    addi s9, s9, -1
    bgtz s9, enemy_updated

    li s6, 31          #respawns all five enemies
    li s7, 24          #respawns enemy at starting x position
    li s8, 1           #start moving right

enemy_updated:
    #Move the projectile if it is active
    beqz s3, projectile_updated

    addi s5, s5, -1
    bgez s5, projectile_updated

    li s3, 0

projectile_updated:
    #check to see if projectile and any enemy are active, otherwise it skips
    beqz s3, hit_checked
    beqz s6, hit_checked

    #Projectile occupies y = s5 through s5 + 2 because it is two units long
    #Its bottom must reach the top of the enemy (10) to count
    addi t0, s5, 2
    li t1, 10
    blt t0, t1, hit_checked

    #Its top must be no lower than the enemy's bottom (17, the bottom edge of its box).
    li t1, 18
    bge s5, t1, hit_checked

    #Check each of the 5 enemies (s10 = 0, 1, 2, 3, 4)
    li s10, 0

hit_loop:
    li t0, 5
    bge s10, t0, hit_checked

    #skip this enemy if its alive bit is 0
    srl t0, s6, s10
    andi t0, t0, 1
    beqz t0, hit_next

    #this enemy's x = formation x + 18 * index
    li t1, 18
    mul t1, t1, s10
    add t1, t1, s7

    #A hit is possible if the projectile's x is within
    #this enemy's horizontal span: t1 through t1 + 6.
    blt s4, t1, hit_next
    addi t2, t1, 7
    bge s4, t2, hit_next

    #Hit: clear this enemy's alive bit and remove the projectile
    li t0, 1
    sll t0, t0, s10
    xor s6, s6, t0
    li s3, 0

    #if that was the last enemy, wait 300 frames before respawning
    bnez s6, hit_checked
    li s9, 300
    j hit_checked

hit_next:
    addi s10, s10, 1
    j hit_loop

hit_checked:
    #Clear previous frame to black
    li t0, CLEAR
    li t1, 0
    sw t1, 0(t0)

    #Draw rectangle at current player position
    mv a0, s1
    mv a1, s2
    li a2, 17
    li a3, 5
    li a4, 3
    call fill_rect

    #Draw the dome on top of that rectangle
    addi a0, s1, 8     # dome center x
    mv a1, s2           # dome baseline y
    li a2, 3           # radius
    li a3, 3           # blue
    call fill_top_semicircle
    
    beqz s6, skip_enemy

    li s10, 0          # enemy index

enemy_draw_loop:
    li t0, 5
    bge s10, t0, skip_enemy

    #skip drawing this enemy if its alive bit is 0
    srl t0, s6, s10
    andi t0, t0, 1
    beqz t0, enemy_draw_next

    #s11 = this enemy's x = formation x + 18 * index
    li t1, 18
    mul t1, t1, s10
    add s11, t1, s7

    # ---- Enemy sprite with its own box: 7 wide x 8 tall, drawn relative to s11, y = 10 to 17 ----
    # Pixel map (2 = box, 1 = enemy, 3 = green inside):
    #   2222222   y = 10
    #   2113112   y = 11
    #   2331332   y = 12
    #   2133312   y = 13
    #   2333332   y = 14
    #   2311132   y = 15
    #   2133312   y = 16
    #   2222222   y = 17

    # box top edge
    mv a0, s11
    li a1, 10
    li a2, 7
    li a3, 1
    li a4, BOX_COLOR
    call fill_rect

    # box bottom edge
    mv a0, s11
    li a1, 17
    li a2, 7
    li a3, 1
    li a4, BOX_COLOR
    call fill_rect

    # box left edge
    mv a0, s11
    li a1, 11
    li a2, 1
    li a3, 6
    li a4, BOX_COLOR
    call fill_rect

    # box right edge
    addi a0, s11, 6
    li a1, 11
    li a2, 1
    li a3, 6
    li a4, BOX_COLOR
    call fill_rect

    # green fill inside the box (the enemy pixels are drawn on top of it)
    addi a0, s11, 1
    li a1, 11
    li a2, 5
    li a3, 6
    li a4, FILL_COLOR
    call fill_rect

    # row 1: left piece
    addi a0, s11, 1
    li a1, 11
    li a2, 2
    li a3, 1
    li a4, ENEMY_COLOR
    call fill_rect

    # row 1: right piece
    addi a0, s11, 4
    li a1, 11
    li a2, 2
    li a3, 1
    li a4, ENEMY_COLOR
    call fill_rect

    # row 2: middle pixel
    addi a0, s11, 3
    li a1, 12
    li a2, 1
    li a3, 1
    li a4, ENEMY_COLOR
    call fill_rect

    # row 3: left pixel
    addi a0, s11, 1
    li a1, 13
    li a2, 1
    li a3, 1
    li a4, ENEMY_COLOR
    call fill_rect

    # row 3: right pixel
    addi a0, s11, 5
    li a1, 13
    li a2, 1
    li a3, 1
    li a4, ENEMY_COLOR
    call fill_rect

    # row 5: middle bar
    addi a0, s11, 2
    li a1, 15
    li a2, 3
    li a3, 1
    li a4, ENEMY_COLOR
    call fill_rect

    # row 6: left pixel
    addi a0, s11, 1
    li a1, 16
    li a2, 1
    li a3, 1
    li a4, ENEMY_COLOR
    call fill_rect

    # row 6: right pixel
    addi a0, s11, 5
    li a1, 16
    li a2, 1
    li a3, 1
    li a4, ENEMY_COLOR
    call fill_rect

enemy_draw_next:
    addi s10, s10, 1
    j enemy_draw_loop

skip_enemy: #extra point to jump too, program continues here regardless

    beqz s3, skip_projectile 
    mv a0, s4        # x
    mv a1, s5        # y
    li a2, 1         # width
    li a3, 3         # height
    li a4, 3         # color
    call fill_rect

skip_projectile:
    #Show the completed frame
    li t0, PRESENT
    sw t0, 0(t0)

    j game_loop



#fill_rect(a0=x, a1=y, a2=width, a3=height, a4=color)
fill_rect:
    mv t0, a1             # current y
    add t4, a1, a3        # ending y

row_loop:
    bge t0, t4, rect_done

    mv t1, a0             # current x
    add t5, a0, a2        # ending x

column_loop:
    bge t1, t5, next_row

    # Address = FB + y*128 + x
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

    # Address = FB + y*128 + x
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