
; TETRIS 8086 


STACK SEGMENT PARA STACK
    DB 64 DUP (' ')
STACK ENDS

DATA SEGMENT PARA 'DATA'
    
    WINDOW_WIDTH DW 140h                 ; 320 px
    WINDOW_HEIGHT DW 0C8h                ; 200 px
    
    ; --- VARIABLES DE ESTADO DEL JUEGO ---
    TIME_AUX DB 00h                        ; Auxiliar para el timer centenas de segundo 
    GAME_ACTIVE DB 01h                     ; 1 = Jugando, 0 = Game Over
    EXITING_GAME DB 00h                    ; Bandera de salida/ Q press
    CURRENT_SCENE DB 00h                   ; 0 = Menu, 1 = Juego
    
    ; --- VARIABLES DE LA PIEZA ---
    CURRENT_PIECE_X  DW 0005h            ; Columna inicial (5 = centro)
    CURRENT_PIECE_Y  DW 0001h            ; Fila inicial
    CURRENT_PIECE_ID DB 06h              ; ID de la pieza
    CURRENT_ROTATION DB 00h              ; 0=0°, 1=90°, 2=180°, 3=270°
	NEXT_PIECE_ID    DB 02h
	SCORE_VAL        DW 0000h            ;puntuacion
    
    PIECE_COLOR      DB 0Ah              ; Color actual
    TEMP_PIECE_COLOR DB 00h              ; Auxiliar color           
    
    ; --- GRAVEDAD ---
    TIMER_GRAVITY    DB 00h                   ; Contador para la caída
    GRAVITY_VELOCITY    DB 06h                ; Velocidad (Más bajo = Más rápido)

    ; --- VARIABLES DE COLISIÓN Y TABLERO ---
    LOGIC_MODE       DB 00h                ; 0=Dibujar, 1=Fijar con ID, 2=Checar
    COLLISION_FLAG   DB 00h                ; 0=Libre, 1=Chocó
    
    ; TABLERO LÓGICO (Matriz 10x20)
    BOARD_GRID       DB 200 DUP(0)         ;array de 200 bytes (10 ancho * 20 alto)
    
    BLOCK_SIZE       DW 0008h            ; Tamaño bloque 8x8
    
    ; --- TEXTOS UI ---
    TXT_TITLE        DB 'TETRIS 8086', '$' 
    TXT_SCORE        DB 'SCORE:', '$'      
    TXT_ZEROS        DB '00000', '$'       
    TXT_NEXT         DB 'NEXT', '$'        
    
    TXT_CTRL_TITLE   DB 'CONTROLS:', '$'   
    TXT_CTRL_L       DB 'A - Left', '$'    
    TXT_CTRL_R       DB 'D - Right', '$'   
    TXT_CTRL_ROT     DB 'SPC - Rot', '$'   
    TXT_CTRL_Q       DB 'Q - Quit', '$'    
    
    TXT_GAME_OVER_TITLE      DB 'GAME OVER', '$'                  
    TXT_GAME_OVER_PLAY_AGAIN DB 'Press R to Restart', '$'   
    TXT_MENU_TITLE           DB 'MAIN MENU', '$'                   
    TXT_MENU_START           DB 'S - Start Game', '$'          
    TXT_MENU_EXIT            DB 'E - Exit Game', '$'            
    
    ; --- DIMENSIONES DEL TABLERO ---
    BORDER_LEFT     DW 0063h    ; X inicial: 99
    BORDER_RIGHT    DW 00B4h    ; X final (99 + 80 ancho + 1 borde)
    BORDER_TOP      DW 0013h    ; Y inicial: 19
    BORDER_DOWN     DW 00B4h    ; Y final (19 + 160 alto + 1 borde)
    BORDER_COLOR    DB 0Fh      ; Blanco
    
    ; --- CAJA NEXT ---
    NEXT_BOX_LEFT   DW 00D2h    ;  X inicial: 210 decimal
    NEXT_BOX_RIGHT  DW 00FAh    ; X final: 250 decimal (210 + 40 ancho)
    NEXT_BOX_TOP    DW 005Ah    ; Y inicial: 90 decimal 
    NEXT_BOX_DOWN   DW 0082h    ; Y final: 130 decimal (90 + 40 alto)

DATA ENDS

CODE SEGMENT PARA 'CODE'

    MAIN PROC FAR
    ASSUME CS: CODE, DS:DATA, SS:STACK
    
    PUSH DS                           
    SUB AX,AX                         
    PUSH AX                           
    MOV AX, DATA                      
    MOV DS, AX                        
    POP AX                            
    POP AX                            
    
    INIT_GAME:
         CALL SET_VIDEO_MODE        ; 1. Limpiar pantalla
         
         CMP CURRENT_SCENE, 00h     ; Ver si es el menu
         JE SHOW_MAIN_MENU          ; salta a SHOW_MAIN_MENU 
         
         ; RESETEAR (Pone Score a 0, limpia tablero, etc.)
         CALL RESET_GAME_STATE

         ; pieza inicial 
         ; Generar Pieza Actual
         CALL GENERATE_RANDOM_ID     ;genera  un numero pusedorandomico(1 al 6)
         MOV CURRENT_PIECE_ID, AL    ;mover ese numero a CURRENT_PIECE_ID
         
		 ;pieza para el next
         ; Generar Siguiente Pieza 
         CALL GENERATE_RANDOM_ID     
         MOV NEXT_PIECE_ID, AL       
         
         ; Dibujado de la UI
         CALL DRAW_BOARD_BOX
         CALL DRAW_NEXT_BOX
         CALL DRAW_UI
         CALL UPDATE_SCORE_TEXT     ; Dibujar el "00000"
         
         ; dibujado de piezas 
         CALL DRAW_NEXT_STATUS      ; Dibuja la pieza en el next 
         CALL DRAW_CURRENT_PIECE    ; Dibuja la pieza que cae
		 
    ; GAME LOOP
    GAME_LOOP:
         ; 1. Verificar estados
         CMP GAME_ACTIVE, 00h      ;estas en  Game over
         JE SHOW_GAME_OVER         ; si es así salta a SHOW_GAME_OVER
         CMP EXITING_GAME, 01h     ;PRESS Q 
         JE START_EXIT_PROCESS     ;Si es asi Return DOS
 
         ; 2. Control de Tiempo
         MOV AH, 2Ch 				;hora
		 
         INT 21h                    ;Pide la hora al sistema 
         CMP DL,TIME_AUX 		   	;Compara centésimas actuales con las guardadas
         JE GAME_LOOP               ;Si son iguales no paso el tiempo
         MOV TIME_AUX, DL           ;Avanzamos y guardar la hora
         
         ; 3. INPUT Y GRAVEDAD
         CALL HANDLE_INPUT          ;Press A, D o espacio
         CALL APPLY_GRAVITY         ;Cae la pieza
         
         JMP GAME_LOOP              ;Volver a 
 
    ; --- MANEJO DE PANTALLAS ---
    SHOW_MAIN_MENU:
        CALL DRAW_MAIN_MENU       	;Esperar S o E 
		CMP EXITING_GAME, 01h       ;Activó la bandera de salida
		JE START_EXIT_PROCESS
        JMP INIT_GAME           	; Inicializar el juego
        
    SHOW_GAME_OVER:
        CALL DRAW_GAME_OVER_MENU    ; Dibuja Game Over y espera R
        JMP INIT_GAME               

    START_EXIT_PROCESS:
        CALL EXIT_TO_DOS            ;Salir a DOS
        RET
    MAIN ENDP
	
    ; =================================================================
    ;      CHECK_FULL_LINES
  
    CHECK_FULL_LINES PROC NEAR
        MOV DX, 19          ; Empezar desde el suelo (Fila 19)
        
    SCAN_LINE_LOOP:         ;Escaneo de lineas 
        CMP DX, 00h           ; ¿Llegamos al techo?
        JL FINISH_SCAN      ; Si DX < 0 , es decir (-1) terminamos.
        
        PUSH DX             ;Guardar fila actual (DX) porque MUL lo daña
        MOV CX, 0           ; Iniciar columna en 0
        
    CHECK_COL_LOOP:
        ; Calcular índice: (Fila * 10) + Columna
        MOV AX, DX           ; cargar fila en AX
        PUSH DX             ; Guardar DX otra vez para el bucle interno
        
        MOV BX, 0Ah         ;10
        MUL BX              ; AX = Fila * 10 (DX:AX) 
        ADD AX, CX          ; + Columna
        
        LEA SI, BOARD_GRID  ;Cargar direccion base del array
        ADD SI, AX          ;Sumar el indice calculado 
        
        CMP BYTE PTR [SI], 0 ; ¿La celda está vacía?
        JE LINE_NOT_FULL     ; Si hay un 0, la línea no sirve. Salir.
        
        POP DX               ; Recuperar DX
        
        INC CX               ;Siguiente columna
        CMP CX, 0Ah
        JL CHECK_COL_LOOP    ; Si x < 10  Siguiente columna
        
        ; linea completa
        POP DX               ; Recuperar fila original 
        CALL DELETE_LINE     ; Llamar a destruir linea
		
		;sumar puntuacion
        PUSH DX              ; Protegemos DX (Fila) y CX (Columna)
        PUSH CX              ; Pq se van a utilizar para este bucle
        
        CALL ADD_SCORE       ; Sumamos 100 y pintamos
        
        POP CX               ; Restauramos
        POP DX
		
		CALL PLAY_LINE_SOUND ;hacer ruido
        
        JMP SCAN_LINE_LOOP

    LINE_NOT_FULL:
        POP DX              ; Limpiar pila 
        POP DX              ; Recuperar fila original
        
        DEC DX              ; Subir a la siguiente fila
        JMP SCAN_LINE_LOOP
        
    FINISH_SCAN:
        RET
    CHECK_FULL_LINES ENDP
	
	; =================================================================
    ; BORRAR LÍNEA
    ; Entrada: DX = Fila a borrar
	
    DELETE_LINE PROC NEAR
        MOV BX, DX          ; Usaremos BX como fila q recorre
        
    SHIFT_LOOP:
        CMP BX, 00h   		
        JE CLEAR_TOP_LINE   ; Si llegamos a la cima, solo limpiamos la 0.
        
        ; Copiar Fila (BX-1) -> Fila (BX)
        MOV CX, 00h
    COPY_COL_LOOP:
        ; mover al registro AX el numero de fila 
		
		;direccion del block de arriba  = ((fila - 1)*10 +columna
        MOV AX, BX
        DEC AX              ; Fila - 1
        PUSH BX             ; Guardar BX
        
        MOV BX, 10
        MUL BX              ; (Fila-1) * 10
        ADD AX, CX          ; + Columna
        
        LEA SI, BOARD_GRID  ;cargar la direccion donde esta el tablero 
        ADD SI, AX			;sumar el desplazamiento
        MOV AL, [SI]        ; Copiar el valor de la memoria en AL (color)
        
        POP BX              ; Recuperar BX
        
        ; Fila Actual/dibujar en destino
		;direccion del block  = ((fila)*10 +columna
        PUSH AX             ; Guardar valor
        
        MOV AX, BX          ; Fila actual
        PUSH BX             ; Guardar BX
        
        MOV BX, 10
        MUL BX              ; Fila * 10
        ADD AX, CX          ; + Columna
        
        LEA DI, BOARD_GRID 
        ADD DI, AX          ;suma la posicion actual
        
        POP BX              ; Recuperar BX
        POP AX              ; Recuperar valor (Color)
        MOV [DI], AL        ; Escribir color en la celda actual
        
        INC CX              ;pasar a la siguiente columna
        CMP CX, 10         
        JL COPY_COL_LOOP    ; si CX < 10, repita el proceso
        
        DEC BX              ; Subir a la siguiente fila para seguir moviendo
        JMP SHIFT_LOOP
        
    CLEAR_TOP_LINE:
        ; La fila 0 siempre se vacía (se rellena con 0)
        MOV CX, 00h
    ZERO_LOOP:
        MOV AX, CX          ; Índice = CX (porque es fila 0)
        LEA DI, BOARD_GRID  ; Apuntar al inicio del array
        ADD DI, AX          ;Moverse a la celda (0, CX)
		
        MOV BYTE PTR [DI], 00h  ;Mover a 0
        INC CX
        CMP CX, 10
        JL ZERO_LOOP
        
        ; Al finalizar el movimiento de memoria, repintamos la pantalla
        CALL REDRAW_BOARD
        RET
    DELETE_LINE ENDP
	
	; =================================================================
    ; REDIBUJAR PANTALLA DESDE MEMORIA

    REDRAW_BOARD PROC NEAR
        ; Guardar el estado de la pieza actual (para no perder su color/pos al redibujar el fondo)
        MOV AL, PIECE_COLOR
        MOV TEMP_PIECE_COLOR, AL
        
        MOV DX, 00h           ; Iniciar Fila 0
    REDRAW_Y:
        MOV CX, 00h         ; Iniciar Columna 0
    REDRAW_X:
        PUSH CX
        PUSH DX
        
        ; Calcular posición en memoria:(Fila * 10) + Columna
        MOV AX, 10
        MUL DX
        ADD AX, CX
        LEA SI, BOARD_GRID
        ADD SI, AX
        MOV AL, [SI]        ; Leer valor (Color o 0)
        
        ; Configurar color para dibujar
        CMP AL, 00h
        JE SET_BLACK_BLOCK  ;Esta vacio el bloque
		
        MOV PIECE_COLOR, AL ; Si hay valor, usar ese color
        JMP DO_PAINT
        
    SET_BLACK_BLOCK:
        MOV PIECE_COLOR, 00h ; Si es 0, pintar negro
        
    DO_PAINT:
        POP DX               ;regresar a las coordenadas originales
        POP CX              
        
        ;modo dibujo para pintar el bloque
        MOV LOGIC_MODE, 00h   
        CALL DRAW_BLOCK_FROM_GRID
        
        INC CX               ;siguiente columna 
        CMP CX, 10
        JL REDRAW_X          ;regresa hasta terminar las 10 columnas
        
        INC DX               ;pasa  a la siguiente filas
        CMP DX, 20          
        JL REDRAW_Y			 ;regresa hasta terminar las 20 filas
        
        ; Restaurar estado de la pieza actual
        MOV AL, TEMP_PIECE_COLOR
        MOV PIECE_COLOR, AL
        
        RET
    REDRAW_BOARD ENDP
	
    ; =================================================================
    ; GRAVEDAD CON COLISIONES
	
    APPLY_GRAVITY PROC NEAR
        INC TIMER_GRAVITY          ;incrementar el contador interno
        MOV AL, TIMER_GRAVITY      
        CMP AL, GRAVITY_VELOCITY   ;Asi espera la cantidad de Gravity_VELOCITY         
        JGE EXECUTE_GRAVITY        ;En frames para que caiga
        JMP EXIT_GRAVITY           ;Si no, salir sin hacer nada
        
        EXECUTE_GRAVITY:
        MOV TIMER_GRAVITY, 00h 	   ;volvemos a 0 el contador 
        
        ; 1. Intentar Mover Abajo
        CALL ERASE_CURRENT_PIECE  	;borrar los datos antes de mover
        INC CURRENT_PIECE_Y      	;bajar a la siguiente fila
        
        ; 2. Radar
        MOV LOGIC_MODE, 2           ;escanea 
        MOV COLLISION_FLAG, 00h		;resetea bandera
        CALL DRAW_CURRENT_PIECE  	;simular dibujo en la nueva Y
        MOV LOGIC_MODE, 0			;mdoo dibujo
        
        CMP COLLISION_FLAG, 01h		;si detecta algo choco
        JE PIECE_LOCKED_ACTION  	; Chocó abajo
        
        CALL DRAW_CURRENT_PIECE     ;Dibujamos LOGIC_MODE 0
        RET

        ; Fijar Pieza y Respawn
        PIECE_LOCKED_ACTION:
            DEC CURRENT_PIECE_Y     ; Regresar a posición válida
            
            ; Dibujar la pieza sobre una pieza/base detectada 
            CALL DRAW_CURRENT_PIECE
            
            ; Guardar en memoria (LOCK)
            MOV LOGIC_MODE, 1       ;modo guardar
            CALL DRAW_CURRENT_PIECE ; Escribe el ID del color en BOARD_GRID
            MOV LOGIC_MODE, 0       ;volvemos al modo pintar 
            
            ; Verificar Líneas 
            CALL CHECK_FULL_LINES 
            
            ; Respawn y next 
            ; Resetear posición al techo
            MOV CURRENT_PIECE_Y, 01h   
            MOV CURRENT_PIECE_X, 05h   
            MOV CURRENT_ROTATION, 00h
            
            ; Current = Next
            MOV AL, NEXT_PIECE_ID
            MOV CURRENT_PIECE_ID, AL
            
            ; Generar next  (Incrementar y ciclar 1-6)
			CALL GENERATE_RANDOM_ID     ; Llama a tu función aleatoria
            MOV NEXT_PIECE_ID, AL       ; Guarda el resultado en NEXT
            
            ; Actualizar la cajita "NEXT"
            CALL DRAW_NEXT_STATUS
            
            ; E) Verificar Game Over/Tablero lleno 
            MOV LOGIC_MODE, 2     		;Radar 
            MOV COLLISION_FLAG, 0
            CALL DRAW_CURRENT_PIECE     ;Verificamos en la posición inicial
            MOV LOGIC_MODE, 0
            
            CMP COLLISION_FLAG, 1       ;Choco al nacer?
            JE FULL_BOARD_GAME_OVER     ;Si es así tablero lleno 

            CALL DRAW_CURRENT_PIECE		; Si no, la dibujamos
            RET
            
        FULL_BOARD_GAME_OVER:
            MOV GAME_ACTIVE, 00h        ;Ir a pantalla de Game over 
            RET

        EXIT_GRAVITY:
            RET
    APPLY_GRAVITY ENDP

    ; =================================================================
    ; INPUT Y MOVIMIENTO 

    HANDLE_INPUT PROC NEAR
        
        ; 1. LEER TECLA
        MOV AH, 01h     ;verifica si esta presionada una tecla          
        INT 16h   		;servicio de teclado 
        JNZ PROCESS_INPUT_KEY   
        JMP EXIT_INPUT_HANDLER_FINAL 
        
        PROCESS_INPUT_KEY:
        MOV AH, 00h     ;lee la tecla         
        INT 16h
        
        CMP AL, 'a' 
        JE TRY_MOVE_LEFT
        CMP AL, 'A' 
        JE TRY_MOVE_LEFT
        
        CMP AL, 'd' 
        JE TRY_MOVE_RIGHT
        CMP AL, 'D' 
        JE TRY_MOVE_RIGHT
        
        CMP AL, 'q'
        JE QUIT_GAME_FINAL_JMP
        CMP AL, 'Q'
        JE QUIT_GAME_FINAL_JMP
        
        CMP AL, 20h ; Espacio
        JE TRY_ROTATE_PIECE
        
        JMP EXIT_INPUT_HANDLER_FINAL

        QUIT_GAME_FINAL_JMP: 
		JMP QUIT_GAME_ACTION

        ;Rotacion de la pieza 
        TRY_ROTATE_PIECE:
            CALL ERASE_CURRENT_PIECE     ;borrar la pieza anterior
            
            MOV BL, CURRENT_ROTATION     ;ver la rotacion en la que esta 
            INC CURRENT_ROTATION         ;siguiente rotacion
            CMP CURRENT_ROTATION, 04h    
            JL CHECK_COLLISION_ROT		 ; ver si termino rotaciones
            MOV CURRENT_ROTATION, 00h
            
            CHECK_COLLISION_ROT:
                ; Usar Radar
                MOV LOGIC_MODE, 2        ;modo deteccion   
                MOV COLLISION_FLAG, 0    
                CALL DRAW_CURRENT_PIECE  ;intenta dibujar sin pintar
                MOV LOGIC_MODE, 0        ;modo  pintar 
                
                CMP COLLISION_FLAG, 1    
                JE CANCEL_ROTATION_PIECE
                
                JMP UPDATE_SCREEN_AND_EXIT ;confirmar pintar y actualizar frame 

            CANCEL_ROTATION_PIECE:
                MOV CURRENT_ROTATION, BL  ; Restaurar rotacion 
                JMP UPDATE_SCREEN_AND_EXIT

        ; Movimiento a la izquierda
        TRY_MOVE_LEFT:
            CALL ERASE_CURRENT_PIECE    
            DEC CURRENT_PIECE_X         ; Tentativo (X= X-1)
            
            ; Radar
            MOV LOGIC_MODE, 2
            MOV COLLISION_FLAG, 0
            CALL DRAW_CURRENT_PIECE
            MOV LOGIC_MODE, 0
            
            CMP COLLISION_FLAG, 1       ; ¿Chocó?
            JE UNDO_MOVE_LEFT           
            
            JMP UPDATE_SCREEN_AND_EXIT  
            
            UNDO_MOVE_LEFT:
                INC CURRENT_PIECE_X     ; Deshacer (X = X + 1)
                JMP UPDATE_SCREEN_AND_EXIT

        ; Movimiento a la derecha 
        TRY_MOVE_RIGHT:
            CALL ERASE_CURRENT_PIECE    
            INC CURRENT_PIECE_X         ; Tentativo (X= X+1)
            
            ; Radar
            MOV LOGIC_MODE, 2
            MOV COLLISION_FLAG, 0
            CALL DRAW_CURRENT_PIECE
            MOV LOGIC_MODE, 0
            
            CMP COLLISION_FLAG, 1       ; ¿Chocó?
            JE UNDO_MOVE_RIGHT          
            
            JMP UPDATE_SCREEN_AND_EXIT  
            
            UNDO_MOVE_RIGHT:
                DEC CURRENT_PIECE_X     ; Deshacer (X= X-1)
                JMP UPDATE_SCREEN_AND_EXIT

        QUIT_GAME_ACTION:
            MOV EXITING_GAME, 01h
            RET
            
        UPDATE_SCREEN_AND_EXIT:
            CALL DRAW_CURRENT_PIECE
            RET
            
        EXIT_INPUT_HANDLER_FINAL:
            RET
            
    HANDLE_INPUT ENDP

    ; =================================================================
    ; RUTINAS DE DIBUJO Y BORRADO DE PIEZAS
	
    ERASE_CURRENT_PIECE PROC NEAR
        MOV AL, PIECE_COLOR         
        MOV TEMP_PIECE_COLOR, AL    
        MOV PIECE_COLOR, 00h        ; Color negro
        CALL DRAW_CURRENT_PIECE     ; llamar a pintar la pieza en negro 
        MOV AL, TEMP_PIECE_COLOR    
        MOV PIECE_COLOR, AL
        RET
    ERASE_CURRENT_PIECE ENDP
    
    ; =================================================================
    ; DIBUJAR PIEZAS PARA EL TETRIS

    DRAW_CURRENT_PIECE PROC NEAR
        
        ; Asignacion de  COLORES
        CMP PIECE_COLOR, 00h    
        JE SELECT_SHAPE_START   
        
        CMP CURRENT_PIECE_ID, 01h 
        JE SET_COLOR_1
        CMP CURRENT_PIECE_ID, 02h
        JE SET_COLOR_2
        CMP CURRENT_PIECE_ID, 03h
        JE SET_COLOR_3
        CMP CURRENT_PIECE_ID, 04h
        JE SET_COLOR_4
        CMP CURRENT_PIECE_ID, 05h
        JE SET_COLOR_5
        CMP CURRENT_PIECE_ID, 06h
        JE SET_COLOR_6
        JMP SELECT_SHAPE_START
        
        SET_COLOR_1: 
			MOV PIECE_COLOR, 09h ; azul
			JMP SELECT_SHAPE_START  
        SET_COLOR_2:
			MOV PIECE_COLOR, 0Eh ; Amarillo
            JMP SELECT_SHAPE_START 
        SET_COLOR_3: 
			MOV PIECE_COLOR, 0Bh ; Cyan
            JMP SELECT_SHAPE_START
        SET_COLOR_4: 
			MOV PIECE_COLOR, 0Dh ; Magenta
            JMP SELECT_SHAPE_START
        SET_COLOR_5: 
			MOV PIECE_COLOR, 0Ch ; Rojo
            JMP SELECT_SHAPE_START
        SET_COLOR_6: 
			MOV PIECE_COLOR, 0Ah ; Verde
            JMP SELECT_SHAPE_START

        SELECT_SHAPE_START:
			CMP CURRENT_PIECE_ID, 03h 
			JE JMP_DRAW_BARRA        
			CMP CURRENT_PIECE_ID, 04h 
			JE JMP_DRAW_C
			CMP CURRENT_PIECE_ID, 05h 
			JE JMP_DRAW_L
			CMP CURRENT_PIECE_ID, 06h 
			JE JMP_DRAW_T
			
			; Piezas Estáticas
			CMP CURRENT_PIECE_ID, 01h
			JNE SHAPE_2_2            ;Si no es igual a 1 salta SHAPE_2_2
			JMP DRAW_SHAPE_1x1      
			
        SHAPE_2_2: 
			JMP DRAW_SHAPE_2x2
        
        ; Trampolines
        JMP_DRAW_BARRA: 
			JMP PROCESS_BARRA_ROTATION
        JMP_DRAW_C:     
			JMP PROCESS_C_ROTATION
        JMP_DRAW_L:     
			JMP PROCESS_L_ROTATION
        JMP_DRAW_T:     
			JMP PROCESS_T_ROTATION
        
        RET 
        
        ; --- Dibujar las formas ---
        DRAW_SHAPE_1x1:
            MOV CX, CURRENT_PIECE_X 
            MOV DX, CURRENT_PIECE_Y 
            CALL DRAW_BLOCK_FROM_GRID	
            RET

        DRAW_SHAPE_2x2:
            MOV CX, CURRENT_PIECE_X 
            MOV DX, CURRENT_PIECE_Y 
            CALL DRAW_BLOCK_FROM_GRID ; Centro
            INC CX 
            CALL DRAW_BLOCK_FROM_GRID ; Der
            INC DX 
            CALL DRAW_BLOCK_FROM_GRID ; Abajo-Der
            DEC CX
            CALL DRAW_BLOCK_FROM_GRID ; Abajo-Izq
            RET

        ; --- BARRA (ID 03) ---
        PROCESS_BARRA_ROTATION:
            CMP CURRENT_ROTATION, 01h 
            JE DRAW_BARRA_VERT
            CMP CURRENT_ROTATION, 03h 
            JE DRAW_BARRA_VERT
            
            ; Horizontal
            MOV CX, CURRENT_PIECE_X     
            MOV DX, CURRENT_PIECE_Y 
            CALL DRAW_BLOCK_FROM_GRID ; 1
            DEC CX 
            CALL DRAW_BLOCK_FROM_GRID ; 2
            ADD CX, 02h 
            CALL DRAW_BLOCK_FROM_GRID ; 3
            INC CX
            CALL DRAW_BLOCK_FROM_GRID ; 4
            RET
            
            ; Vertical
            DRAW_BARRA_VERT:
            MOV CX, CURRENT_PIECE_X
            MOV DX, CURRENT_PIECE_Y
            CALL DRAW_BLOCK_FROM_GRID ; 1
            DEC DX
            CALL DRAW_BLOCK_FROM_GRID ; 2
            ADD DX, 02h
            CALL DRAW_BLOCK_FROM_GRID ; 3
            INC DX
            CALL DRAW_BLOCK_FROM_GRID ; 4
            RET

        ; --- C (ID 04) ---
        PROCESS_C_ROTATION:
            CMP CURRENT_ROTATION, 00h
            JNE CHK_C_1
            JMP DRAW_C_0
            CHK_C_1:
            CMP CURRENT_ROTATION, 01h
            JNE CHK_C_2
            JMP DRAW_C_1
            CHK_C_2:
            CMP CURRENT_ROTATION, 02h
            JNE CHK_C_3
            JMP DRAW_C_2
            CHK_C_3:
            JMP DRAW_C_3

            DRAW_C_0: ; [
                MOV CX, CURRENT_PIECE_X
                MOV DX, CURRENT_PIECE_Y
                CALL DRAW_BLOCK_FROM_GRID
                DEC DX
                CALL DRAW_BLOCK_FROM_GRID
                INC CX
                CALL DRAW_BLOCK_FROM_GRID
                DEC CX
                ADD DX, 02h
                CALL DRAW_BLOCK_FROM_GRID
                INC CX
                CALL DRAW_BLOCK_FROM_GRID
                RET
            DRAW_C_1: ; U
                MOV CX, CURRENT_PIECE_X
                MOV DX, CURRENT_PIECE_Y
                CALL DRAW_BLOCK_FROM_GRID
                DEC CX
                CALL DRAW_BLOCK_FROM_GRID
                DEC DX
                CALL DRAW_BLOCK_FROM_GRID
                INC DX
                ADD CX, 02h
                CALL DRAW_BLOCK_FROM_GRID
                DEC DX
                CALL DRAW_BLOCK_FROM_GRID
                RET
            DRAW_C_2: ; ]
                MOV CX, CURRENT_PIECE_X
                MOV DX, CURRENT_PIECE_Y
                CALL DRAW_BLOCK_FROM_GRID
                DEC DX
                CALL DRAW_BLOCK_FROM_GRID
                DEC CX
                CALL DRAW_BLOCK_FROM_GRID
                INC CX
                ADD DX, 02h
                CALL DRAW_BLOCK_FROM_GRID
                DEC CX
                CALL DRAW_BLOCK_FROM_GRID
                RET
            DRAW_C_3: ; n
                MOV CX, CURRENT_PIECE_X
                MOV DX, CURRENT_PIECE_Y
                CALL DRAW_BLOCK_FROM_GRID
                DEC CX
                CALL DRAW_BLOCK_FROM_GRID
                INC DX
                CALL DRAW_BLOCK_FROM_GRID
                DEC DX
                ADD CX, 02h
                CALL DRAW_BLOCK_FROM_GRID
                INC DX
                CALL DRAW_BLOCK_FROM_GRID
                RET
        
        ; --- L (ID 05) ---
        PROCESS_L_ROTATION:
            CMP CURRENT_ROTATION, 00h
            JNE CHK_L_1
            JMP DRAW_L_0
            CHK_L_1:
            CMP CURRENT_ROTATION, 01h
            JNE CHK_L_2
            JMP DRAW_L_1
            CHK_L_2:
            CMP CURRENT_ROTATION, 02h
            JNE CHK_L_3
            JMP DRAW_L_2
            CHK_L_3:
            JMP DRAW_L_3

            DRAW_L_0:
                MOV CX, CURRENT_PIECE_X
                MOV DX, CURRENT_PIECE_Y 
                CALL DRAW_BLOCK_FROM_GRID
                DEC CX
                CALL DRAW_BLOCK_FROM_GRID
                ADD CX, 02h
                CALL DRAW_BLOCK_FROM_GRID
                DEC DX
                CALL DRAW_BLOCK_FROM_GRID
                RET
            DRAW_L_1:
                MOV CX, CURRENT_PIECE_X
                MOV DX, CURRENT_PIECE_Y
                CALL DRAW_BLOCK_FROM_GRID
                DEC DX
                CALL DRAW_BLOCK_FROM_GRID
                ADD DX, 2
                CALL DRAW_BLOCK_FROM_GRID
                INC CX
                CALL DRAW_BLOCK_FROM_GRID
                RET
            DRAW_L_2:
                MOV CX, CURRENT_PIECE_X
                MOV DX, CURRENT_PIECE_Y
                CALL DRAW_BLOCK_FROM_GRID
                INC CX
                CALL DRAW_BLOCK_FROM_GRID
                SUB CX, 2
                CALL DRAW_BLOCK_FROM_GRID
                INC DX
                CALL DRAW_BLOCK_FROM_GRID
                RET
            DRAW_L_3:
                MOV CX, CURRENT_PIECE_X
                MOV DX, CURRENT_PIECE_Y
                CALL DRAW_BLOCK_FROM_GRID
                INC DX
                CALL DRAW_BLOCK_FROM_GRID
                SUB DX, 2
                CALL DRAW_BLOCK_FROM_GRID
                DEC CX
                CALL DRAW_BLOCK_FROM_GRID
                RET

        ; --- T (ID 06) ---
        PROCESS_T_ROTATION:
            CMP CURRENT_ROTATION, 0
            JNE CHK_T_1
            JMP DRAW_T_0
            CHK_T_1:
            CMP CURRENT_ROTATION, 1
            JNE CHK_T_2
            JMP DRAW_T_1
            CHK_T_2:
            CMP CURRENT_ROTATION, 2
            JNE CHK_T_3
            JMP DRAW_T_2
            CHK_T_3:
            JMP DRAW_T_3

            DRAW_T_0:
                MOV CX, CURRENT_PIECE_X
                MOV DX, CURRENT_PIECE_Y
                CALL DRAW_BLOCK_FROM_GRID
                DEC CX
                CALL DRAW_BLOCK_FROM_GRID
                ADD CX, 2
                CALL DRAW_BLOCK_FROM_GRID
                DEC CX
                INC DX
                CALL DRAW_BLOCK_FROM_GRID
                RET
            DRAW_T_1:
                MOV CX, CURRENT_PIECE_X
                MOV DX, CURRENT_PIECE_Y
                CALL DRAW_BLOCK_FROM_GRID 
                DEC DX
                CALL DRAW_BLOCK_FROM_GRID 
                ADD DX, 2
                CALL DRAW_BLOCK_FROM_GRID 
                DEC DX
                DEC CX
                CALL DRAW_BLOCK_FROM_GRID 
                RET
            DRAW_T_2:
                MOV CX, CURRENT_PIECE_X
                MOV DX, CURRENT_PIECE_Y
                CALL DRAW_BLOCK_FROM_GRID 
                DEC CX
                CALL DRAW_BLOCK_FROM_GRID 
                ADD CX, 2
                CALL DRAW_BLOCK_FROM_GRID 
                DEC CX
                DEC DX
                CALL DRAW_BLOCK_FROM_GRID 
                RET
            DRAW_T_3:
                MOV CX, CURRENT_PIECE_X
                MOV DX, CURRENT_PIECE_Y
                CALL DRAW_BLOCK_FROM_GRID 
                DEC DX
                CALL DRAW_BLOCK_FROM_GRID 
                ADD DX, 2
                CALL DRAW_BLOCK_FROM_GRID 
                DEC DX
                INC CX
                CALL DRAW_BLOCK_FROM_GRID 
                RET
    DRAW_CURRENT_PIECE ENDP

    ; =================================================================
    ; DIBUJAR / GUARDAR / DETECTAR

    DRAW_BLOCK_FROM_GRID PROC NEAR
        PUSH CX
        PUSH DX
        
        ; 1. REVISAR MODO
        CMP LOGIC_MODE, 1
        JE MODE_LOCK_PIECE      ; Guardar en memoria
        CMP LOGIC_MODE, 2
        JE MODE_CHECK_COLLISION ; Radar Visual
        JMP MODE_DRAW_PIXELS    ; Dibujar normal

        ; --- Modo 1:guardar ---
        MODE_LOCK_PIECE:
            MOV AX, 10
            MUL DX              ; AX = Fila * 10
            ADD AX, CX          ; AX = (Fila * 10) + Columna
            LEA SI, BOARD_GRID  ;Buscar inicio de BOARD en memoria 
            ADD SI, AX          ;Apuntar a la celda específica 

			MOV AL, PIECE_COLOR
            MOV BYTE PTR [SI], AL ;Guardar el color en esa celda de memoria 
            JMP END_DRAW_BLOCK    ; Saltar a dibujar bloque 

        ; --- Modo 2: radar ---
        MODE_CHECK_COLLISION:
            ; Limites Numéricos de las paredes y piso 
            CMP CX, 0
            JL SIGNAL_COLLISION 
            CMP CX, 9
            JG SIGNAL_COLLISION 
            CMP DX, 19
            JG SIGNAL_COLLISION 
            
            ; Checar contra otras piezas 
            MOV AX, 10
            MUL DX              ; AX = Fila * 10
            ADD AX, CX          ; AX = (Fila * 10) + Columna
            LEA SI, BOARD_GRID  ;Buscar inicio de BOARD en memoria
            ADD SI, AX
            CMP BYTE PTR [SI], 0  ; ¿Está vacío?
            JNE SIGNAL_COLLISION  ; Si no es 0 choco
            JMP END_DRAW_BLOCK   
            
        SIGNAL_COLLISION:
            MOV COLLISION_FLAG, 1  ;aqui se pone la bandera en 1 para verificar colision 
            JMP END_DRAW_BLOCK

        ; --- Modo 0: dibujar ---
        MODE_DRAW_PIXELS:   
            MOV AX, CX          	;cargar X 
            MOV BX, BLOCK_SIZE  	;Cargar 8
            MUL BX              	;X * 8
            ADD AX, BORDER_LEFT  	;Sumar margen izquierdo (para centrar tablero)
            INC AX  				; +1 para no pintar sobre el borde blanco            
            MOV CX, AX          	; CX AHORA ES PÍXEL X
			
			   
            MOV AX, DX          
            MOV BX, BLOCK_SIZE  
            MUL BX              
            ADD AX, BORDER_TOP       ; Sumar margen superior (para centrar tablero)
            INC AX              
            MOV DX, AX  
			
			;Limite vertical 
			; limite = Inicio + Tamaño - 1 
            MOV BX, DX          
            ADD BX, BLOCK_SIZE       
            DEC BX                  ;suelo 

		    ;Limite Horizontal
            MOV SI, CX                
            ADD SI, BLOCK_SIZE  
            DEC SI   				;pared derecha            
            
            MOV DI, CX                 ;pared izquiera           
            
            DRAW_BLOCK_Y_LOOP:
                MOV CX, DI          ;reiniciamos a pared izquierda  
                DRAW_BLOCK_X_LOOP:
                    MOV AH, 0Ch          ;Función BIOS: "Escribir Píxel Gráfico"
                    MOV AL, PIECE_COLOR 
                    PUSH BX              ;Guardar el Límite del Suelo
                    MOV BH, 00h
                    INT 10h
                    POP BX               ;Regresamos 
                    INC CX
                    CMP CX, SI            ;Choco con la pared del bloque?
                    JLE DRAW_BLOCK_X_LOOP ;Si CX <= SI, sigue pintando píxeles.
					INC DX
					CMP DX, BX            ;ver si choco con el suelo 
					JLE DRAW_BLOCK_Y_LOOP ;Si DX <= BX, vuelve a empezar una nueva línea.

        END_DRAW_BLOCK:
        POP DX
        POP CX
        RET
    DRAW_BLOCK_FROM_GRID ENDP

    ; =================================================================
    ; UI HANDLERS

    DRAW_UI PROC NEAR
        ; Titulo
        MOV AH, 02h
        MOV BH, 00h
        MOV DH, 01h
        MOV DL, 0Ch
        INT 10h
        MOV AH,09h
        LEA DX, TXT_TITLE
        INT 21h
        
        ; Score
        MOV AH, 02h
        MOV BH, 00h
        MOV DH, 04h
        MOV DL, 1Ah
        INT 10h
        MOV AH,09h
        LEA DX, TXT_SCORE
        INT 21h
        
        MOV AH, 02h
        MOV BH, 00h
        MOV DH, 05h
        MOV DL, 1Ah
        INT 10h
        MOV AH,09h
        LEA DX, TXT_ZEROS
        INT 21h
        
        ; Next
        MOV AH, 02h
        MOV BH, 00h
        MOV DH, 0Ah
        MOV DL, 1Ah
        INT 10h
        MOV AH,09h
        LEA DX, TXT_NEXT
        INT 21h
        
        ; Controles
        MOV AH, 02h
        MOV BH, 00h
        MOV DH, 06h
        MOV DL, 02h
        INT 10h
        MOV AH,09h
        LEA DX, TXT_CTRL_TITLE
        INT 21h
        
        MOV AH, 02h
        MOV BH, 00h
        MOV DH, 08h
        MOV DL, 02h
        INT 10h
        MOV AH,09h
        LEA DX, TXT_CTRL_L
        INT 21h
        
        MOV AH, 02h
        MOV BH, 00h
        MOV DH, 0Ah
        MOV DL, 02h
        INT 10h
        MOV AH,09h
        LEA DX, TXT_CTRL_R
        INT 21h
        
        MOV AH, 02h
        MOV BH, 00h
        MOV DH, 0Ch
        MOV DL, 02h
        INT 10h
        MOV AH,09h
        LEA DX, TXT_CTRL_ROT
        INT 21h
        
        MOV AH, 02h
        MOV BH, 00h
        MOV DH, 0Eh
        MOV DL, 02h
        INT 10h
        MOV AH,09h
        LEA DX, TXT_CTRL_Q
        INT 21h
        RET
    DRAW_UI ENDP
    
    DRAW_BOARD_BOX PROC NEAR
        MOV DX, BORDER_TOP    ;pared vertical   
        DRAW_VERT_LOOP:
            MOV AH, 0Ch          ;Función: Escribir Píxel
            MOV AL, BORDER_COLOR ;Color: Blanco (0Fh)
            MOV BH, 00h          ; Página 0
            MOV CX, BORDER_LEFT 
            INT 10h              ;pintar pared izquierda 
            MOV CX, BORDER_RIGHT
            INT 10h				 ;pintar pared derecha 
            INC DX              
            CMP DX, BORDER_DOWN  ;llegamos al suelo 
            JLE DRAW_VERT_LOOP  
            
        MOV CX, BORDER_LEFT     
        DRAW_HORIZ_LOOP:
            MOV AH, 0Ch         
            MOV AL, BORDER_COLOR
            MOV BH, 00h
            MOV DX, BORDER_TOP    
            INT 10h				;pintar arriba izquierda 
            MOV DX, BORDER_DOWN 
            INT 10h				;pintar abajo izquierda 
            INC CX              
            CMP CX, BORDER_RIGHT
            JLE DRAW_HORIZ_LOOP 
        RET
    DRAW_BOARD_BOX ENDP
    
    DRAW_NEXT_BOX PROC NEAR
	MOV DX, NEXT_BOX_TOP      ; [SETUP] Y = 90 (5Ah)
			
			DRAW_NEXT_V_LOOP:
				MOV AH, 0Ch
				MOV AL, BORDER_COLOR
				MOV BH, 00h
				
				; Pared Izquierda de la cajita
				MOV CX, NEXT_BOX_LEFT  ; X = 210 (D2h)
				INT 10h
				
				; Pared Derecha de la cajita
				MOV CX, NEXT_BOX_RIGHT ; X = 250 (FAh)
				INT 10h
				
				; Bajar un píxel
				INC DX
				CMP DX, NEXT_BOX_BOTTOM ; ¿Llegamos a Y = 130 (82h)?
				JLE DRAW_NEXT_V_LOOP    ; Repetir
				
			MOV CX, NEXT_BOX_LEFT      ; [SETUP] X = 210 (D2h)
			
			DRAW_NEXT_H_LOOP:
				MOV AH, 0Ch
				MOV AL, BORDER_COLOR
				MOV BH, 00h
				
				; Techo de la cajita
				MOV DX, NEXT_BOX_TOP    ; Y = 90 (5Ah)
				INT 10h
				
				; Suelo de la cajita
				MOV DX, NEXT_BOX_BOTTOM ; Y = 130 (82h)
				INT 10h
				
				; Avanzar a la derecha
				INC CX
				CMP CX, NEXT_BOX_RIGHT  ; ¿Llegamos a X = 250 (FAh)?
				JLE DRAW_NEXT_H_LOOP    ; Repetir
				
			RET
    DRAW_NEXT_BOX ENDP
    
    SET_VIDEO_MODE PROC NEAR
        MOV AH, 00h		;Función BIOS: Set Video Mode
        MOV AL, 13h   	; Modo: VGA 320x200, 256 colores
        INT 10h
        RET
    SET_VIDEO_MODE ENDP
    
    EXIT_TO_DOS PROC NEAR
		; PASO 1: RESTAURAR MODO TEXTO
        MOV AH, 00h
        MOV AL, 03h 	; Modo: Texto 80x25  
        INT 10h
		; PASO 2: DEVOLVER EL CONTROL
        MOV AH, 4Ch   ; Función DOS: Terminar Programa
        INT 21h
    EXIT_TO_DOS ENDP

    DRAW_MAIN_MENU PROC NEAR
	
        CALL SET_VIDEO_MODE
        MOV AH, 02h 
        MOV DH, 04h 
        MOV DL, 0Ah 
        INT 10h
        MOV AH,09h
        LEA DX, TXT_MENU_TITLE  
        INT 21h

        MOV AH, 02h
        MOV DH, 08h
        MOV DL, 08h
        INT 10h
        MOV AH,09h
        LEA DX, TXT_MENU_START
        INT 21h
        
		
		MOV AH, 02h ; Posicionar Cursor
        MOV DH, 0Ah ; Fila 10 (Dos líneas más abajo que Start)
        MOV DL, 08h ; Columna 8 (Alineado a la izquierda)
        INT 10h
        
        MOV AH, 09h ; Imprimir Cadena
        LEA DX, TXT_MENU_EXIT ; Asegúrese que esta variable exista en DATA
        INT 21h
		
		
        MENU_WAIT:
            MOV AH, 00h
            INT 16h
            CMP AL, 'S'
            JE START_GAME_ACTION
            CMP AL, 's'
            JE START_GAME_ACTION
            CMP AL, 'E'
            JE EXIT_GAME_ACTION
            CMP AL, 'e'
            JE EXIT_GAME_ACTION
            JMP MENU_WAIT
            
        START_GAME_ACTION:
            MOV CURRENT_SCENE, 01h
            MOV GAME_ACTIVE, 01h
            RET
        EXIT_GAME_ACTION:
            MOV EXITING_GAME, 01h
            RET
    DRAW_MAIN_MENU ENDP

    DRAW_GAME_OVER_MENU PROC NEAR
	
        CALL SET_VIDEO_MODE
        MOV AH, 02h 
        MOV BH, 00h 
        MOV DH, 04h 
        MOV DL, 0Ah 
        INT 10h
        MOV AH,09h
        LEA DX, TXT_GAME_OVER_TITLE 
        INT 21h

        MOV AH, 02h 
        MOV BH, 00h 
        MOV DH, 06h 
        MOV DL, 0Ah 
        INT 10h
        MOV AH,09h
        LEA DX, TXT_SCORE 
        INT 21h
        
        MOV AH, 02h 
        MOV BH, 00h 
        MOV DH, 06h 
        MOV DL, 11h 
        INT 10h
        MOV AH,09h
        LEA DX, TXT_ZEROS 
        INT 21h
        
        MOV AH, 02h 
        MOV BH, 00h 
        MOV DH, 0Ah 
        MOV DL, 06h 
        INT 10h
        MOV AH,09h
        LEA DX, TXT_GAME_OVER_PLAY_AGAIN 
        INT 21h
        
        GO_WAIT:
            MOV AH, 00h
            INT 16h
            CMP AL, 'R'
            JE RESTART_GAME
            CMP AL,'r'
            JE RESTART_GAME
            CMP AL, 'E'
            JE EXIT_TO_MAIN_MENU
            CMP AL,'e'
            JE EXIT_TO_MAIN_MENU
            JMP GO_WAIT
            
        RESTART_GAME:
            MOV GAME_ACTIVE, 01h 
            MOV CURRENT_SCENE, 01h 
            RET 
        EXIT_TO_MAIN_MENU:
            MOV GAME_ACTIVE, 01h 
            MOV CURRENT_SCENE, 00h 
            RET
    DRAW_GAME_OVER_MENU ENDP
	
	ADD_SCORE PROC NEAR
        ; SUMAR
        ADD SCORE_VAL, 100 
        CALL UPDATE_SCORE_TEXT  ; Actualizamos la pantalla para que el jugador lo vea
        
        ; Ver para aumentar la velocidad
        CMP SCORE_VAL, 500     
        JGE SET_HARD_MODE      
        RET 
		
    SET_HARD_MODE:
        MOV GRAVITY_VELOCITY, 03h    ; Aumenta la velocidad
        RET
    ADD_SCORE ENDP
	
	
	; =================================================================
    ; CONVERTIR NÚMERO A TEXTO Y PINTAR 
	
    UPDATE_SCORE_TEXT PROC NEAR
        

        MOV AX, SCORE_VAL   ; Cargar el número
        MOV BX, 10          ; Divisor (10) en BX
        
        LEA SI, TXT_ZEROS   ; SI apunta al inicio del texto "00000$"
        ADD SI, 4           ; Movemos SI al final (último '0' )
        
        MOV CX, 5           ; Vamos a procesar 5 dígitos
        
    CONVERT_LOOP:
        XOR DX, DX          ; Limpiar DX obligatorio antes de dividir
        DIV BX              ; AX / 10 -> AX=Cociente, DX=Residuo (El dígito)
        
        ADD DL, 30h         ; Convertir número a ASCII (0 -> '0')
        MOV [SI], DL        ; Guardar letra en la cadena
        
        DEC SI              ; Mover puntero a la izquierda
        LOOP CONVERT_LOOP   ; Repetir 5 veces (CX--)
        
        ; 2. PINTAR EN PANTALLA
        ; Posicionar Cursor
        MOV AH, 02h
        MOV BH, 00h
        MOV DH, 05h         ; Fila 5
        MOV DL, 1Ah         ; Columna 26
        INT 10h
        
        ; Imprimir Cadena Actualizada terminada en $
        MOV AH, 09h        
        LEA DX, TXT_ZEROS
        INT 21h
        
        RET
    UPDATE_SCORE_TEXT ENDP
	
    ; =================================================================
    ; DIBUJAR LA CAJA "NEXT" 

    DRAW_NEXT_STATUS PROC NEAR
        ; 1. BORRAR EL CONTENIDO DE LA CAJA (Pintar negro)
        MOV CX, 212         ; X inicio
    CLEAR_NEXT_Y:
        MOV DX, 92          ; Y inicio
    CLEAR_NEXT_X:
        MOV AH, 0Ch
        MOV AL, 00h         ; Negro
        MOV BH, 00h
        INT 10h
        INC DX
        CMP DX, 128
        JL CLEAR_NEXT_X
        INC CX
        CMP CX, 248
        JL CLEAR_NEXT_Y
        
        ; 2. DIBUJAR LA SIGUIENTE PIEZA
        
        ; Configurar color
        CMP NEXT_PIECE_ID, 01h
        JE N_COL_1
        CMP NEXT_PIECE_ID, 02h
        JE N_COL_2
        CMP NEXT_PIECE_ID, 03h
        JE N_COL_3
        CMP NEXT_PIECE_ID, 04h
        JE N_COL_4
        CMP NEXT_PIECE_ID, 05h
        JE N_COL_5
        CMP NEXT_PIECE_ID, 06h
        JE N_COL_6
        JMP DRAW_N_SHAPE
        
        N_COL_1: 
			MOV AL, 09h ; Azul
			JMP SET_N_COLOR
        N_COL_2: 
			MOV AL, 0Eh ; Amarillo
			JMP SET_N_COLOR
        N_COL_3: 
			MOV AL, 0Bh ; Cyan
			JMP SET_N_COLOR
        N_COL_4:
			MOV AL, 0Dh ; Magenta
			JMP SET_N_COLOR
        N_COL_5: 
			MOV AL, 0Ch ; Rojo
            JMP SET_N_COLOR
        N_COL_6: 
			MOV AL, 0Ah ; Verde
            JMP SET_N_COLOR
        
        SET_N_COLOR:
        MOV PIECE_COLOR, AL 
        
        DRAW_N_SHAPE:
        ; Seleccionar forma
        CMP NEXT_PIECE_ID, 01h ; 1x1
        JE DRAW_N_1
        CMP NEXT_PIECE_ID, 02h ; 2x2
        JE DRAW_N_2
        CMP NEXT_PIECE_ID, 03h ; Barra
        JE DRAW_N_3
        CMP NEXT_PIECE_ID, 04h ; C
        JE DRAW_N_4
        CMP NEXT_PIECE_ID, 05h ; L
        JE DRAW_N_5
        CMP NEXT_PIECE_ID, 06h ; T
        JE DRAW_N_6
        RET

        ; -geometria relativa 
        
        DRAW_N_1: ; 1x1
            MOV CX, 02h 
            MOV DX, 02h 
            CALL DRAW_BLOCK_NEXT
            RET
            
        DRAW_N_2: ; 2x2
            MOV CX, 01h 
            MOV DX, 01h
            CALL DRAW_BLOCK_NEXT
            INC CX
            CALL DRAW_BLOCK_NEXT
            INC DX
            CALL DRAW_BLOCK_NEXT
            DEC CX
            CALL DRAW_BLOCK_NEXT
            RET
            
        DRAW_N_3: ; Barra 
            MOV CX, 02h   ; Centro en X
            MOV DX, 00h   ; Empezar arriba
            CALL DRAW_BLOCK_NEXT
            INC DX      ; Bajar 1
            CALL DRAW_BLOCK_NEXT
            INC DX      ; Bajar 2
            CALL DRAW_BLOCK_NEXT
            INC DX      ; Bajar 3
            CALL DRAW_BLOCK_NEXT
            RET
            
        DRAW_N_4: ; C 
            ; Dibujamos la base (3 bloques)
            MOV CX, 0   ; Izquierda
            MOV DX, 2   ; Abajo
            CALL DRAW_BLOCK_NEXT
            INC CX      ; Centro-Abajo
            CALL DRAW_BLOCK_NEXT
            INC CX      ; Derecha-Abajo
            CALL DRAW_BLOCK_NEXT
            
            ; Dibujamos las puntas de arriba
            MOV CX, 0   ; Izquierda
            MOV DX, 1   ; Arriba
            CALL DRAW_BLOCK_NEXT
            
            MOV CX, 2   ; Derecha
            ; DX sigue en 1
            CALL DRAW_BLOCK_NEXT
            RET
            
        DRAW_N_5: ; L
            MOV CX, 1
            MOV DX, 2 ; Centro
            CALL DRAW_BLOCK_NEXT
            DEC CX    ; Izq
            CALL DRAW_BLOCK_NEXT
            ADD CX, 2 ; Der
            CALL DRAW_BLOCK_NEXT
            DEC DX    ; Arriba-Der
            CALL DRAW_BLOCK_NEXT
            RET
            
        DRAW_N_6: ; T
            MOV CX, 1
            MOV DX, 2 ; Centro
            CALL DRAW_BLOCK_NEXT
            DEC CX    ; Izq
            CALL DRAW_BLOCK_NEXT
            ADD CX, 2 ; Der
            CALL DRAW_BLOCK_NEXT
            DEC CX    ; Volver centro
            DEC DX    ; Arriba
            CALL DRAW_BLOCK_NEXT
            RET
            
    DRAW_NEXT_STATUS ENDP
	
	; =================================================================
    ; DIBUJAR BLOQUE EN CAJA NEXT
	
DRAW_BLOCK_NEXT PROC NEAR
        PUSH CX             ; Guardamos Rel_X
        PUSH DX             ; Guardamos Rel_Y 
        
        ; calcular pixel X 
        MOV AX, CX
        MOV BX, 8
        MUL BX              ; DX= 0
        ADD AX, 214         ; 210 (Base) + 4 (Margen) -> Sumamos de una vez
        MOV CX, AX          ; CX = Pixel X
        
        ; calcular pixel Y 
        MOV BX, SP          ; Copiamos el puntero de la pila a BX
        MOV AX, [BX]        ; LEEMOS lo que hay en el TOP (El DX Original)
        
        MOV BX, 8
        MUL BX
        ADD AX, 94          ; 90 (Base) + 4 (Margen)
        MOV DX, AX          ; DX = Pixel Y
        
        ;Configurar los limites 
        ; Límite Y (Abajo) -> BP 
        MOV BP, DX          
        ADD BP, 8         
        
        ; Límite X (Derecha) -> USAR SI
        MOV SI, CX
        ADD SI, 8           ; SI = Límite X
        
        MOV DI, CX          
        
    NEXT_Y_LOOP:
        MOV CX, DI          ; Reset X 
        
        NEXT_X_LOOP:
            MOV AH, 0Ch
            MOV AL, PIECE_COLOR
            MOV BH, 00h     ; Página 0
            INT 10h         
            
            INC CX
            CMP CX, SI      ; Comparamos con Límite X
            JL NEXT_X_LOOP
        
        INC DX
        CMP DX, BP          ; Comparamos con Límite Y 
        JL NEXT_Y_LOOP
        
        POP DX              ; Restauramos originales
        POP CX
        RET
    DRAW_BLOCK_NEXT ENDP
	
	; =================================================================
    ; GENERAR ID ALEATORIO (1-6) - USO PURO DE REGISTROS

; 
    GENERATE_RANDOM_ID PROC NEAR
        ; 1. Leer el contador del timer directamente del hardware
        IN AL, 40h          ; Obtiene un valor entre 0 y 255 (cambia rapidísimo)
        
        ; 2. Preparar la división para obtener un rango 1-6
        XOR AH, AH          ; Limpiamos AH para usar AX completo (AX = 00xx)
        MOV CL, 6           ; Queremos 6 piezas posibles
        DIV CL              ; División: AX / 6
                            ; Resultado: AL = Cociente, AH = Residuo (0 a 5)
        ; 3. Ajustar el resultado
        MOV AL, AH          ; Movemos el residuo a AL
        INC AL              ; Sumamos 1 para obtener rango 1-6
        
        RET
    GENERATE_RANDOM_ID ENDP
	
	; =================================================================
    ; SONIDO
	
    PLAY_LINE_SOUND PROC NEAR
        ; Guardamos todo porque CHECK_FULL_LINES
        PUSH AX
        PUSH BX
        PUSH CX
        PUSH DX

        ; 1. Configurar PIT (Timer)
        MOV AL, 10110110b   ; Canal 2, Modo 3, señal cuadrada
        OUT 43h, AL			;controla Timer: ahora sabe que tiene q generar ondas 

        ; 2. Frecuencia (517 Hz)
        MOV AX, 0900h       ; Divisor
        OUT 42h, AL         ; Low
        OUT 42h, AH         ; High

        ; 3. Encender Parlante
        IN AL, 61h          ;leer el estado actual para el sonido
        MOV AH, AL          ; Guardar estado original
        OR AL, 00000011b    ; Bits 0 y 1 ON
        OUT 61h, AL

        ; 4. Esperar (El Delay destruye CX y DX)
        MOV CX, 05h         ; Duración
        MOV DX, 0FFFFh		; CX*DX, TIEMPO
        CALL DELAY_SOUND

        ; 5. Apagar Parlante
        MOV AL, AH          ; Recuperar estado original
        OUT 61h, AL

        ; RESTAURACIÓN: Devolvemos los registros intactos al juego
        POP DX
        POP CX
        POP BX
        POP AX
        RET
    PLAY_LINE_SOUND ENDP

    ; =================================================================
    ; RETARDO 
 
    DELAY_SOUND PROC NEAR
    WAIT_LOOP:
        DEC DX       ;DECRECER OFFFFh
        JNZ WAIT_LOOP ; si no es zero salta
        DEC CX       ;DECRECER VUELTA
        JNZ WAIT_LOOP
        RET
    DELAY_SOUND ENDP
	
	; =================================================================
    ; RESETEAR ESTADO DEL JUEGO 

    RESET_GAME_STATE PROC NEAR
        
        ; 1. Reiniciar Variables de Lógica
        MOV SCORE_VAL, 0        ; Puntuación a 0
        MOV GRAVITY_VELOCITY, 0Ah    ; Velocidad normal
        MOV TIMER_GRAVITY, 0    ; Reiniciar reloj
        MOV COLLISION_FLAG, 0   ; Quitar alarmas
        
        ; 2. Limpiar toda la matriz del tablero (Poner ceros)
        ; Usamos CX como contador (200 casillas)
        MOV CX, 200            
        LEA SI, BOARD_GRID      ; Apuntar al inicio del array
        
    RESET_MEMORY_LOOP:
        MOV BYTE PTR [SI], 0    ; Escribir 0 (Vacío)
        INC SI                  ; Siguiente byte
        LOOP RESET_MEMORY_LOOP  ; Resta 1 a CX y repite si no es 0
        
        RET
    RESET_GAME_STATE ENDP
	
CODE ENDS
END