; ============================================================
; REMOTE AREA RESOURCE DATABASE MANAGEMENT SYSTEM
; Assembly Language Program for Raspberry Pi (EMU8086 compatible)
; HITEC University, Taxila - Department of Computer Science
; ============================================================

.model small
.stack 100h

.data
    ; === DATABASE STRUCTURE ===
    max_records equ 50
    record_size equ 31  ; Sr(1) + Name(20) + Family(1) + Water(2) + Floor(2) + Pulses(2) + Newline(2) + Terminator(1)
    database db max_records * record_size dup('$')
    record_count db 0

    ; === MENU SYSTEM ===
    menu_title db 13,10,'   REMOTE AREA RESOURCE DATABASE SYSTEM   ',13,10
               db '=============================================',13,10
               db '1. ADD New Record',13,10
               db '2. VIEW All Records',13,10
               db '3. UPDATE Existing Record',13,10
               db '4. DELETE Record',13,10
               db '5. SORT Records',13,10
               db '6. SHOW Total Statistics',13,10
               db '7. EXIT Program',13,10
               db '=============================================',13,10
               db 'Enter choice (1-7): $'

    ; === TABLE HEADERS ===
    header_line db 13,10,'Sr#  Name                 Family  Water   Floor   Pulses',13,10
                db '---- -------------------- ------ ------- ------- -------',13,10,'$'

    ; === SORTING MENU ===
    sort_menu db 13,10,'=== SORTING OPTIONS ===',13,10
              db '1. Sort by Family Members',13,10
              db '2. Sort by Water Consumption',13,10
              db '3. Sort by Floor Consumption',13,10
              db '4. Sort by Pulses Consumption',13,10
              db '5. Back to Main Menu',13,10
              db 'Select option: $'

    ; === PROMPTS ===
    prompt_sr db 13,10,'Enter Serial Number (1-99): $'
    prompt_name db 13,10,'Enter Name: $'
    prompt_family db 13,10,'Enter Family Members: $'
    prompt_water db 13,10,'Enter Water (liters): $'
    prompt_floor db 13,10,'Enter Floor (kg): $'
    prompt_pulses db 13,10,'Enter Pulses (kg): $'

    ; === MESSAGES ===
    msg_success db 13,10,'Operation successful!$'
    msg_duplicate db 13,10,'ERROR: Serial Number already exists!$'
    msg_notfound db 13,10,'ERROR: Record not found!$'
    msg_invalid db 13,10,'ERROR: Invalid input!$'
    msg_empty db 13,10,'Database is empty!$'
    msg_record_added db 13,10,'Record added successfully!$'

    ; === STATISTICS ===
    stats_title db 13,10,'=== AREA STATISTICS ===',13,10,'$'
    stats_family db 'Total Family Members: $'
    stats_water db 'Total Water Consumption: $'
    stats_floor db 'Total Floor Consumption: $'
    stats_pulses db 'Total Pulses Consumption: $'
    units_liters db ' liters$'
    units_kg db ' kg$'

    ; === SAMPLE DATA AS STRINGS ===
    sample1 db '1,Ali,5,60,20,5',13,10,'$'
    sample2 db '2,Hassan,8,80,30,8',13,10,'$'
    sample3 db '3,Akram,6,70,15,6',13,10,'$'

    ; === TEMPORARY VARIABLES ===
    temp_sr db 0
    temp_name db 21 dup('$')
    temp_family db 0
    temp_water dw 0
    temp_floor dw 0
    temp_pulses dw 0

    input_buffer db 10 dup(0)
    newline db 13,10,'$'
    space db ' $'
    comma db ','
    temp_buffer db 32 dup('$')  ; For sorting swaps

    ; For statistics
    total_family dw 0
    total_water dw 0
    total_floor dw 0
    total_pulses dw 0

    ; Display buffers
    display_sr db '   $'
    display_name db '                    $'  ; 20 spaces
    display_family db '     $'
    display_water db '       $'
    display_floor db '       $'
    display_pulses db '       $'

.code
main proc
    mov ax, @data
    mov ds, ax
    mov es, ax

    ; Initialize with sample data
    call initialize_sample_data

main_menu:
    call clear_screen
    call display_menu

    ; Get user choice
    mov ah, 01h
    int 21h

    ; Process menu choice
    cmp al, '1'
    je add_record
    cmp al, '2'
    je view_records
    cmp al, '3'
    je update_record
    cmp al, '4'
    je delete_record
    cmp al, '5'
    je sort_records
    cmp al, '6'
    je show_statistics
    cmp al, '7'
    je exit_program

    ; Invalid choice
    call show_error
    call wait_for_key
    jmp main_menu

add_record:
    call add_new_record
    jmp main_menu

view_records:
    call view_all_records
    jmp main_menu

update_record:
    call update_existing_record
    jmp main_menu

delete_record:
    call delete_existing_record
    jmp main_menu

sort_records:
    call sort_database_menu
    jmp main_menu

show_statistics:
    call show_total_statistics
    jmp main_menu

exit_program:
    mov ax, 4c00h
    int 21h
main endp

; ============================================
; INITIALIZE WITH SAMPLE DATA
; ============================================
initialize_sample_data proc
    pusha

    ; Add sample record 1
    mov si, offset sample1
    call parse_and_store_record

    ; Add sample record 2
    mov si, offset sample2
    call parse_and_store_record

    ; Add sample record 3
    mov si, offset sample3
    call parse_and_store_record

    mov record_count, 3
    popa
    ret
initialize_sample_data endp

; ============================================
; PARSE AND STORE RECORD FROM STRING
; ============================================
parse_and_store_record proc
    pusha

    ; Find position for new record
    mov al, record_count
    mov bl, record_size
    mul bl
    mov di, offset database
    add di, ax

    ; Copy the entire string
    mov cx, 0
copy_loop:
    mov al, [si]
    cmp al, '$'
    je copy_done
    mov [di], al
    inc si
    inc di
    inc cx
    cmp cx, record_size
    jl copy_loop

copy_done:
    inc record_count
    popa
    ret
parse_and_store_record endp

; ============================================
; ADD NEW RECORD
; ============================================
add_new_record proc
    pusha
    call clear_screen

    ; Get Serial Number
get_sr:
    mov dx, offset prompt_sr
    call print_string

    mov ah, 0Ah
    mov dx, offset input_buffer
    mov byte ptr [input_buffer], 3
    int 21h

    ; Convert to number
    mov si, offset input_buffer + 2
    call string_to_number
    cmp ax, 0
    jle invalid_sr_input
    mov temp_sr, al

    ; Check for duplicate
    call find_record_by_sr
    cmp si, -1
    jne duplicate_found

    ; Get Name
    mov dx, offset prompt_name
    call print_string

    mov ah, 0Ah
    mov dx, offset temp_name
    mov byte ptr [temp_name], 20
    int 21h

    ; Get Family Members
    mov dx, offset prompt_family
    call print_string
    call read_number
    mov temp_family, al

    ; Get Water Consumption
    mov dx, offset prompt_water
    call print_string
    call read_number
    mov temp_water, ax

    ; Get Floor Consumption
    mov dx, offset prompt_floor
    call print_string
    call read_number
    mov temp_floor, ax

    ; Get Pulses Consumption
    mov dx, offset prompt_pulses
    call print_string
    call read_number
    mov temp_pulses, ax

    ; Store the record
    call store_record

    mov dx, offset msg_record_added
    call print_string
    jmp add_done

duplicate_found:
    mov dx, offset msg_duplicate
    call print_string
    jmp get_sr

invalid_sr_input:
    mov dx, offset msg_invalid
    call print_string
    jmp get_sr

add_done:
    call wait_for_key
    popa
    ret
add_new_record endp

; ============================================
; STORE RECORD IN DATABASE
; ============================================
store_record proc
    pusha

    ; Find position for new record
    mov al, record_count
    mov bl, record_size
    mul bl
    mov di, offset database
    add di, ax

    ; Store Serial Number
    mov al, temp_sr
    add al, '0'
    mov [di], al
    inc di

    ; Store comma
    mov al, ','
    mov [di], al
    inc di

    ; Store Name
    mov si, offset temp_name + 2
    mov cx, 0
store_name_loop:
    mov al, [si]
    cmp al, 13
    je store_name_done
    mov [di], al
    inc si
    inc di
    inc cx
    cmp cx, 20
    jl store_name_loop
store_name_done:
    mov al, ','
    mov [di], al
    inc di

    ; Store Family Members
    mov al, temp_family
    add al, '0'
    mov [di], al
    inc di
    mov al, ','
    mov [di], al
    inc di

    ; Store Water
    mov ax, temp_water
    call number_to_string
    mov si, offset input_buffer
store_water_loop:
    mov al, [si]
    cmp al, '$'
    je store_water_done
    mov [di], al
    inc si
    inc di
    jmp store_water_loop
store_water_done:
    mov al, ','
    mov [di], al
    inc di

    ; Store Floor
    mov ax, temp_floor
    call number_to_string
    mov si, offset input_buffer
store_floor_loop:
    mov al, [si]
    cmp al, '$'
    je store_floor_done
    mov [di], al
    inc si
    inc di
    jmp store_floor_loop
store_floor_done:
    mov al, ','
    mov [di], al
    inc di

    ; Store Pulses
    mov ax, temp_pulses
    call number_to_string
    mov si, offset input_buffer
store_pulses_loop:
    mov al, [si]
    cmp al, '$'
    je store_pulses_done
    mov [di], al
    inc si
    inc di
    jmp store_pulses_loop
store_pulses_done:
    mov word ptr [di], 0A0Dh  ; CRLF
    add di, 2
    mov byte ptr [di], '$'    ; Terminator

    ; Increment record count
    inc record_count

    popa
    ret
store_record endp

; ============================================
; VIEW ALL RECORDS
; ============================================
view_all_records proc
    pusha
    call clear_screen

    ; Check if database is empty
    cmp record_count, 0
    jne display_records

    mov dx, offset msg_empty
    call print_string
    jmp view_done

display_records:
    ; Display header
    mov dx, offset header_line
    call print_string

    ; Display all records
    mov si, offset database
    mov cl, record_count

display_loop:
    cmp cl, 0
    je view_done

    ; Check if record is empty
    mov al, [si]
    cmp al, '$'
    je skip_record

    ; Parse and display the record
    call parse_display_record

skip_record:
    ; Move to next record
    add si, record_size
    dec cl
    jmp display_loop

view_done:
    call wait_for_key
    popa
    ret
view_all_records endp

; ============================================
; PARSE AND DISPLAY RECORD
; ============================================
parse_display_record proc
    pusha

    ; Parse Serial Number
    mov al, [si]
    sub al, '0'
    mov temp_sr, al

    ; Display Serial Number
    mov dl, temp_sr
    add dl, '0'
    call print_char
    mov cx, 3
    call print_spaces

    ; Skip comma
    inc si

    ; Display Name (until comma)
    mov cx, 0
display_name_loop:
    mov al, [si]
    cmp al, ','
    je name_done
    call print_char
    inc si
    inc cx
    jmp display_name_loop
name_done:
    ; Print spaces to align
    mov bx, 20
    sub bx, cx
display_name_spaces:
    cmp bx, 0
    jle skip_name_spaces
    mov dl, ' '
    call print_char
    dec bx
    jmp display_name_spaces
skip_name_spaces:
    mov cx, 2
    call print_spaces

    ; Display Family Members
    mov al, [si]
    mov dl, al
    call print_char
    sub al, '0'
    mov temp_family, al

    ; Skip comma
    inc si
    inc si

    mov cx, 3
    call print_spaces

    ; Display Water
    call read_next_number
    mov temp_water, ax
    call print_number
    mov cx, 3
    call print_spaces

    ; Display Floor
    call read_next_number
    mov temp_floor, ax
    call print_number
    mov cx, 3
    call print_spaces

    ; Display Pulses
    call read_next_number
    mov temp_pulses, ax
    call print_number

    ; New line
    mov dx, offset newline
    call print_string

    popa
    ret
parse_display_record endp

; ============================================
; READ NEXT NUMBER FROM CSV
; ============================================
read_next_number proc
    push bx
    push cx

    xor ax, ax
    xor bx, bx

read_digit_csv:
    mov bl, [si]
    cmp bl, ','
    je number_done_csv
    cmp bl, 13
    je number_done_csv

    sub bl, '0'
    mov cx, 10
    mul cx
    add ax, bx
    inc si
    jmp read_digit_csv

number_done_csv:
    inc si  ; Skip delimiter

    pop cx
    pop bx
    ret
read_next_number endp

; ============================================
; UPDATE EXISTING RECORD
; ============================================
update_existing_record proc
    pusha
    call clear_screen

    ; Get Serial Number to update
    mov dx, offset prompt_sr
    call print_string
    call read_number
    mov temp_sr, al

    ; Find record
    call find_record_by_sr
    cmp si, -1
    jne record_found_update

    mov dx, offset msg_notfound
    call print_string
    jmp update_done

record_found_update:
    ; Save original si position
    mov bx, si  ; bx = start of record

    ; Display current record
    mov dx, offset newline
    call print_string
    mov dx, offset header_line
    call print_string
    call parse_display_record

    ; Restore si to start of record
    mov si, bx

    ; Get new values
    mov dx, offset newline
    call print_string
    mov dx, offset prompt_name
    call print_string

    ; Skip Sr# and comma
    add si, 2

    ; Read new name
    mov ah, 0Ah
    mov dx, offset temp_name
    mov byte ptr [temp_name], 20
    int 21h

    ; Store new name
    mov di, si
    mov si, offset temp_name + 2
copy_new_name:
    mov al, [si]
    cmp al, 13
    je name_copy_done
    mov [di], al
    inc si
    inc di
    jmp copy_new_name
name_copy_done:

    ; Add comma
    mov byte ptr [di], ','
    inc di

    ; Get Family Members
    mov dx, offset prompt_family
    call print_string
    call read_number
    mov temp_family, al

    ; Store Family
    mov al, temp_family
    add al, '0'
    mov [di], al
    inc di
    mov byte ptr [di], ','
    inc di

    ; Get Water Consumption
    mov dx, offset prompt_water
    call print_string
    call read_number
    mov temp_water, ax

    ; Store Water
    mov ax, temp_water
    call number_to_string
    mov si, offset input_buffer
store_water_update:
    mov al, [si]
    cmp al, '$'
    je store_water_done_update
    mov [di], al
    inc si
    inc di
    jmp store_water_update
store_water_done_update:
    mov byte ptr [di], ','
    inc di

    ; Get Floor Consumption
    mov dx, offset prompt_floor
    call print_string
    call read_number
    mov temp_floor, ax

    ; Store Floor
    mov ax, temp_floor
    call number_to_string
    mov si, offset input_buffer
store_floor_update:
    mov al, [si]
    cmp al, '$'
    je store_floor_done_update
    mov [di], al
    inc si
    inc di
    jmp store_floor_update
store_floor_done_update:
    mov byte ptr [di], ','
    inc di

    ; Get Pulses Consumption
    mov dx, offset prompt_pulses
    call print_string
    call read_number
    mov temp_pulses, ax

    ; Store Pulses
    mov ax, temp_pulses
    call number_to_string
    mov si, offset input_buffer
store_pulses_update:
    mov al, [si]
    cmp al, '$'
    je store_pulses_done_update
    mov [di], al
    inc si
    inc di
    jmp store_pulses_update
store_pulses_done_update:
    mov word ptr [di], 0A0Dh  ; CRLF
    add di, 2
    mov byte ptr [di], '$'    ; Terminator

    mov dx, offset msg_success
    call print_string

update_done:
    call wait_for_key
    popa
    ret
update_existing_record endp

; ============================================
; DELETE EXISTING RECORD
; ============================================
delete_existing_record proc
    pusha
    call clear_screen

    ; Get Serial Number to delete
    mov dx, offset prompt_sr
    call print_string
    call read_number
    mov temp_sr, al

    ; Find record
    call find_record_by_sr
    cmp si, -1
    jne record_found_delete

    mov dx, offset msg_notfound
    call print_string
    jmp delete_done

record_found_delete:
    ; Mark record as deleted (fill with $)
    mov cx, record_size
    mov al, '$'
    rep stosb

    ; Decrement record count
    dec record_count
    mov dx, offset msg_success
    call print_string

delete_done:
    call wait_for_key
    popa
    ret
delete_existing_record endp

; ============================================
; SORT DATABASE MENU
; ============================================
sort_database_menu proc
    pusha

sort_menu_display:
    call clear_screen
    mov dx, offset sort_menu
    call print_string

    ; Get sorting option
    mov ah, 01h
    int 21h

    cmp al, '1'
    je sort_by_family
    cmp al, '2'
    je sort_by_water
    cmp al, '3'
    je sort_by_floor
    cmp al, '4'
    je sort_by_pulses
    cmp al, '5'
    je sort_done

    call show_error
    jmp sort_menu_display

sort_by_family:
    call bubble_sort_family
    mov dx, offset msg_success
    call print_string
    jmp sort_complete

sort_by_water:
    call bubble_sort_water
    mov dx, offset msg_success
    call print_string
    jmp sort_complete

sort_by_floor:
    call bubble_sort_floor
    mov dx, offset msg_success
    call print_string
    jmp sort_complete

sort_by_pulses:
    call bubble_sort_pulses
    mov dx, offset msg_success
    call print_string

sort_complete:
    ; For now, just show success message
    ; Full sorting would need more complex implementation

sort_done:
    call wait_for_key
    popa
    ret
sort_database_menu endp

; ============================================
; BUBBLE SORT BY FAMILY MEMBERS
; ============================================
bubble_sort_family proc
    pusha

    mov cl, record_count
    dec cl  ; n-1 passes

outer_loop_family:
    cmp cl, 0
    je sort_family_done

    mov si, offset database
    mov ch, cl  ; inner loop counter

inner_loop_family:
    cmp ch, 0
    je next_pass_family

    ; Check if current record is empty
    mov al, [si]
    cmp al, '$'
    je skip_compare_family

    ; Get family value of current record
    push si
    add si, 2  ; Skip Sr# and comma
    ; Skip name
skip_name_sort_f:
    mov al, [si]
    inc si
    cmp al, ','
    jne skip_name_sort_f
    ; Now at family field
    mov al, [si]
    sub al, '0'
    mov bl, al  ; bl = current family
    pop si

    ; Get family value of next record
    push si
    mov di, si
    add di, record_size
    ; Check if next record is empty
    mov al, [di]
    cmp al, '$'
    je skip_swap_family

    add di, 2  ; Skip Sr# and comma
    ; Skip name
skip_name_sort_f2:
    mov al, [di]
    inc di
    cmp al, ','
    jne skip_name_sort_f2
    ; Now at family field
    mov al, [di]
    sub al, '0'
    mov bh, al  ; bh = next family
    pop si

    ; Compare and swap if needed
    cmp bl, bh
    jle no_swap_family

    ; Swap records
    call swap_records

no_swap_family:
skip_swap_family:
skip_compare_family:
    add si, record_size
    dec ch
    jmp inner_loop_family

next_pass_family:
    dec cl
    jmp outer_loop_family

sort_family_done:
    popa
    ret
bubble_sort_family endp

; ============================================
; BUBBLE SORT BY WATER CONSUMPTION
; ============================================
bubble_sort_water proc
    pusha

    mov cl, record_count
    dec cl  ; n-1 passes

outer_loop_water:
    cmp cl, 0
    je sort_water_done

    mov si, offset database
    mov ch, cl  ; inner loop counter

inner_loop_water:
    cmp ch, 0
    je next_pass_water

    ; Check if current record is empty
    mov al, [si]
    cmp al, '$'
    je skip_compare_water

    ; Get water value of current record
    push si
    call get_water_value
    mov bx, ax  ; bx = current water
    pop si

    ; Get water value of next record
    push si
    mov di, si
    add di, record_size
    ; Check if next record is empty
    mov al, [di]
    cmp al, '$'
    je skip_swap_water

    push di
    call get_water_value
    mov dx, ax  ; dx = next water
    pop di
    pop si

    ; Compare and swap if needed
    cmp bx, dx
    jle no_swap_water

    ; Swap records
    call swap_records

no_swap_water:
skip_swap_water:
skip_compare_water:
    add si, record_size
    dec ch
    jmp inner_loop_water

next_pass_water:
    dec cl
    jmp outer_loop_water

sort_water_done:
    popa
    ret
bubble_sort_water endp

; ============================================
; BUBBLE SORT BY FLOOR CONSUMPTION
; ============================================
bubble_sort_floor proc
    pusha

    mov cl, record_count
    dec cl  ; n-1 passes

outer_loop_floor:
    cmp cl, 0
    je sort_floor_done

    mov si, offset database
    mov ch, cl  ; inner loop counter

inner_loop_floor:
    cmp ch, 0
    je next_pass_floor

    ; Check if current record is empty
    mov al, [si]
    cmp al, '$'
    je skip_compare_floor

    ; Get floor value of current record
    push si
    call get_floor_value
    mov bx, ax  ; bx = current floor
    pop si

    ; Get floor value of next record
    push si
    mov di, si
    add di, record_size
    ; Check if next record is empty
    mov al, [di]
    cmp al, '$'
    je skip_swap_floor

    push di
    call get_floor_value
    mov dx, ax  ; dx = next floor
    pop di
    pop si

    ; Compare and swap if needed
    cmp bx, dx
    jle no_swap_floor

    ; Swap records
    call swap_records

no_swap_floor:
skip_swap_floor:
skip_compare_floor:
    add si, record_size
    dec ch
    jmp inner_loop_floor

next_pass_floor:
    dec cl
    jmp outer_loop_floor

sort_floor_done:
    popa
    ret
bubble_sort_floor endp

; ============================================
; BUBBLE SORT BY PULSES CONSUMPTION
; ============================================
bubble_sort_pulses proc
    pusha

    mov cl, record_count
    dec cl  ; n-1 passes

outer_loop_pulses:
    cmp cl, 0
    je sort_pulses_done

    mov si, offset database
    mov ch, cl  ; inner loop counter

inner_loop_pulses:
    cmp ch, 0
    je next_pass_pulses

    ; Check if current record is empty
    mov al, [si]
    cmp al, '$'
    je skip_compare_pulses

    ; Get pulses value of current record
    push si
    call get_pulses_value
    mov bx, ax  ; bx = current pulses
    pop si

    ; Get pulses value of next record
    push si
    mov di, si
    add di, record_size
    ; Check if next record is empty
    mov al, [di]
    cmp al, '$'
    je skip_swap_pulses

    push di
    call get_pulses_value
    mov dx, ax  ; dx = next pulses
    pop di
    pop si

    ; Compare and swap if needed
    cmp bx, dx
    jle no_swap_pulses

    ; Swap records
    call swap_records

no_swap_pulses:
skip_swap_pulses:
skip_compare_pulses:
    add si, record_size
    dec ch
    jmp inner_loop_pulses

next_pass_pulses:
    dec cl
    jmp outer_loop_pulses

sort_pulses_done:
    popa
    ret
bubble_sort_pulses endp

; ============================================
; GET WATER VALUE FROM RECORD (SI points to record start)
; ============================================
get_water_value proc
    push si
    add si, 2  ; Skip Sr# and comma
    ; Skip name
skip_name_water:
    mov al, [si]
    inc si
    cmp al, ','
    jne skip_name_water
    ; Skip family and comma
    add si, 2
    ; Now at water field
    call read_next_number
    pop si
    ret
get_water_value endp

; ============================================
; GET FLOOR VALUE FROM RECORD (SI points to record start)
; ============================================
get_floor_value proc
    push si
    add si, 2  ; Skip Sr# and comma
    ; Skip name
skip_name_floor:
    mov al, [si]
    inc si
    cmp al, ','
    jne skip_name_floor
    ; Skip family and comma
    add si, 2
    ; Skip water and comma
    call read_next_number
    add si, 1  ; Skip comma
    ; Now at floor field
    call read_next_number
    pop si
    ret
get_floor_value endp

; ============================================
; GET PULSES VALUE FROM RECORD (SI points to record start)
; ============================================
get_pulses_value proc
    push si
    add si, 2  ; Skip Sr# and comma
    ; Skip name
skip_name_pulses:
    mov al, [si]
    inc si
    cmp al, ','
    jne skip_name_pulses
    ; Skip family and comma
    add si, 2
    ; Skip water and comma
    call read_next_number
    add si, 1  ; Skip comma
    ; Skip floor and comma
    call read_next_number
    add si, 1  ; Skip comma
    ; Now at pulses field
    call read_next_number
    pop si
    ret
get_pulses_value endp

; ============================================
; SWAP TWO RECORDS (SI and SI+record_size)
; ============================================
swap_records proc
    pusha

    mov di, offset temp_buffer
    mov cx, record_size
    ; Copy first record to temp
copy_to_temp:
    mov al, [si]
    mov [di], al
    inc si
    inc di
    loop copy_to_temp

    ; Copy second record to first position
    mov di, si
    sub di, record_size  ; Back to first record position
    mov si, di
    add si, record_size  ; Second record position
    mov cx, record_size
copy_second_to_first:
    mov al, [si]
    mov [di], al
    inc si
    inc di
    loop copy_second_to_first

    ; Copy temp to second position
    mov si, offset temp_buffer
    mov cx, record_size
copy_temp_to_second:
    mov al, [si]
    mov [di], al
    inc si
    inc di
    loop copy_temp_to_second

    popa
    ret
swap_records endp

; ============================================
; SHOW TOTAL STATISTICS
; ============================================
show_total_statistics proc
    pusha
    call clear_screen

    ; Check if database is empty
    cmp record_count, 0
    jne calculate_stats
    mov dx, offset msg_empty
    call print_string
    jmp stats_done

calculate_stats:
    mov dx, offset stats_title
    call print_string

    ; Initialize totals
    mov total_family, 0
    mov total_water, 0
    mov total_floor, 0
    mov total_pulses, 0

    ; Parse all records and calculate totals
    mov si, offset database
    mov cl, record_count

stats_loop:
    cmp cl, 0
    je display_stats

    ; Skip empty records
    mov al, [si]
    cmp al, '$'
    je skip_stats_record

    ; Parse record for statistics
    call parse_for_statistics

skip_stats_record:
    add si, record_size
    dec cl
    jmp stats_loop

display_stats:
    ; Display Family Members Total
    mov dx, offset stats_family
    call print_string
    mov dx, total_family
    call print_number
    mov dx, offset newline
    call print_string

    ; Display Water Total
    mov dx, offset stats_water
    call print_string
    mov dx, total_water
    call print_number
    mov dx, offset units_liters
    call print_string
    mov dx, offset newline
    call print_string

    ; Display Floor Total
    mov dx, offset stats_floor
    call print_string
    mov dx, total_floor
    call print_number
    mov dx, offset units_kg
    call print_string
    mov dx, offset newline
    call print_string

    ; Display Pulses Total
    mov dx, offset stats_pulses
    call print_string
    mov dx, total_pulses
    call print_number
    mov dx, offset units_kg
    call print_string

stats_done:
    call wait_for_key
    popa
    ret
show_total_statistics endp

; ============================================
; PARSE RECORD FOR STATISTICS
; ============================================
parse_for_statistics proc
    pusha

    ; Skip Sr# and comma
    add si, 2

    ; Skip Name (until comma)
skip_name_stats:
    mov al, [si]
    inc si
    cmp al, ','
    jne skip_name_stats

    ; Read Family Members
    mov al, [si]
    sub al, '0'
    mov ah, 0
    add total_family, ax

    ; Skip comma
    add si, 2

    ; Read Water
    call read_next_number_stats
    add total_water, ax

    ; Read Floor
    call read_next_number_stats
    add total_floor, ax

    ; Read Pulses
    call read_next_number_stats
    add total_pulses, ax

    popa
    ret
parse_for_statistics endp

; ============================================
; READ NEXT NUMBER FOR STATISTICS
; ============================================
read_next_number_stats proc
    push bx
    push cx

    xor ax, ax
    xor bx, bx

read_digit_stats:
    mov bl, [si]
    cmp bl, ','
    je number_done_stats
    cmp bl, 13
    je number_done_stats

    sub bl, '0'
    mov cx, 10
    mul cx
    add ax, bx
    inc si
    jmp read_digit_stats

number_done_stats:
    inc si  ; Skip delimiter

    pop cx
    pop bx
    ret
read_next_number_stats endp

; ============================================
; UTILITY FUNCTIONS
; ============================================

; Find record by Serial Number
; Returns SI = offset of record, or -1 if not found
find_record_by_sr proc
    push ax
    push bx
    push cx

    mov si, offset database
    mov cl, record_count

search_loop_find:
    cmp cl, 0
    je not_found_find

    mov al, [si]
    cmp al, '$'
    je skip_empty

    sub al, '0'
    cmp al, temp_sr
    je found_record

skip_empty:
    add si, record_size
    dec cl
    jmp search_loop_find

found_record:
    ; SI already points to record
    jmp find_done

not_found_find:
    mov si, -1

find_done:
    pop cx
    pop bx
    pop ax
    ret
find_record_by_sr endp

; Convert string to number (SI points to string)
string_to_number proc
    push bx
    push cx

    xor ax, ax
    xor bx, bx

convert_loop:
    mov bl, [si]
    cmp bl, 13
    je convert_done
    cmp bl, '0'
    jb convert_done
    cmp bl, '9'
    ja convert_done

    sub bl, '0'
    mov cx, 10
    mul cx
    add ax, bx
    inc si
    jmp convert_loop

convert_done:
    pop cx
    pop bx
    ret
string_to_number endp

; Convert number in AX to string (stored in input_buffer)
number_to_string proc
    pusha
    mov si, offset input_buffer
    mov cx, 0
    mov bx, 10

    ; Handle zero
    cmp ax, 0
    jne convert_num
    mov byte ptr [si], '0'
    inc si
    jmp num_done

convert_num:
    xor dx, dx
    div bx
    add dl, '0'
    push dx
    inc cx
    test ax, ax
    jnz convert_num

store_digits:
    pop dx
    mov [si], dl
    inc si
    loop store_digits

num_done:
    mov byte ptr [si], '$'
    popa
    ret
number_to_string endp

; Read number from user
read_number proc
    push bx
    push cx

    ; Clear buffer
    mov byte ptr [input_buffer], 3
    mov byte ptr [input_buffer+1], 0

    mov ah, 0Ah
    mov dx, offset input_buffer
    int 21h

    ; Convert to number
    mov si, offset input_buffer + 2
    call string_to_number

    pop cx
    pop bx
    ret
read_number endp

; Print spaces (CX = number of spaces)
print_spaces proc
    push ax
    push cx
    push dx
    mov ah, 02h
    mov dl, ' '

print_space_loop:
    int 21h
    loop print_space_loop

    pop dx
    pop cx
    pop ax
    ret
print_spaces endp

; Print number in DX
print_number proc
    pusha
    mov ax, dx
    mov cx, 0
    mov bx, 10

    ; Handle zero
    cmp ax, 0
    jne divide_num
    mov dl, '0'
    mov ah, 02h
    int 21h
    jmp print_num_done

divide_num:
    xor dx, dx
    div bx
    push dx
    inc cx
    test ax, ax
    jnz divide_num

display_digits_num:
    pop dx
    add dl, '0'
    mov ah, 02h
    int 21h
    loop display_digits_num

print_num_done:
    popa
    ret
print_number endp

; Print string at DX
print_string proc
    pusha
    mov ah, 09h
    int 21h
    popa
    ret
print_string endp

; Print character in DL
print_char proc
    push ax
    mov ah, 02h
    int 21h
    pop ax
    ret
print_char endp

; Clear screen
clear_screen proc
    pusha
    mov ax, 0600h
    mov bh, 07h
    mov cx, 0000h
    mov dx, 184Fh
    int 10h
    mov ah, 02h
    mov bh, 0
    mov dx, 0000h
    int 10h
    popa
    ret
clear_screen endp

; Wait for key press
wait_for_key proc
    pusha
    mov dx, offset newline
    call print_string
    mov ah, 09h
    lea dx, press_any_key_msg
    int 21h
    mov ah, 01h
    int 21h
    popa
    ret
press_any_key_msg db 13,10,'Press any key to continue...$'
wait_for_key endp

; Show error message
show_error proc
    push dx
    mov dx, offset msg_invalid
    call print_string
    pop dx
    ret
show_error endp

; Display menu
display_menu proc
    push dx
    mov dx, offset menu_title
    call print_string
    pop dx
    ret
display_menu endp

end main