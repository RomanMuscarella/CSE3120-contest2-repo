INCLUDE Irvine32.inc
INCLUDE Bomberman.inc

.data

; Stores the starting address of the curr row while drawing map
rowS DWORD ?


; Stores the randomly selected special block pos
specialX DWORD ?
specialY DWORD ?


enemyX BYTE 0
enemyY BYTE 0
enemyActive BYTE 0

enemyDir DWORD -MAP_WIDTH, MAP_WIDTH, -1, 1

;Enemy pathfinding (BFS) Dear God I made BFS in assembly Dr Chan would be so proud of me
pathVisited BYTE (MAP_WIDTH * MAP_HEIGHT) DUP(0)
pathQ DWORD (MAP_WIDTH * MAP_HEIGHT) DUP(?)
pathFirstStep DWORD (MAP_WIDTH * MAP_HEIGHT) DUP(?)

pathH DWORD 0
pathT DWORD 0

pathTarget DWORD 0
pathRes DWORD -1


; Access shared variables from main
EXTERN map : BYTE
EXTERN xPos : BYTE
EXTERN yPos : BYTE


.code
; Generates a random map with the following
; Permanent border, Destructible Blocks, Player, and a Special Destructible Block meant to send you to the next level
; Special Destructible Block has not been implemented yet
GenMap Proc

	push eax
	push ebx 
	push edi 
	push esi
	
	;ESI points to the curr position in the map array
	mov esi, OFFSET map

	;EBX tracks the curr row
	mov ebx, 0


MapGenR:
	
	;EDI tracks the curr col
	mov edi, 0


MapGenC:

	; Makes the outer border of the map indestructible wall	
	cmp ebx, 0
	je GenWall

	cmp ebx, MAP_HEIGHT-1
	je GenWall

	cmp edi, 0
	je GenWall

	cmp edi, MAP_WIDTH-1
	je GenWall

	; Randomly generates a destructible block or empty space
	mov eax, 4
	; RandomRange is an Irvine command that gives a random number from 0 to EAX-1
	; In this case because EAX = 4, it gives (cmp eax, 0) a 25% chance to be a destructible block
	call RandomRange

	cmp eax, 0
	je GenBlock

	; Generate empty tile
	mov BYTE PTR [esi], EMPTY
	jmp NextCell

GenWall:
	
	; Generates a permanent wall
	mov BYTE PTR [esi], WALL
	jmp NextCell


GenBlock:

	; Generates a destructible block
	mov BYTE PTR [esi], BLOCK


NextCell:

	; Moves to the next pos in the map
	inc esi
	inc edi

	cmp edi, MAP_WIDTH
	jl MapGenC

	; Moves to next row
	inc ebx

	cmp ebx, MAP_HEIGHT
	jl MapGenR

	; Place the player in the upper-left corner of the map that is not an indestructible block
	; There could be better code here to create a potential difficulty to this by making the number in map[] a variable position so that we could have different map sizes
	mov BYTE PTR map[MAP_WIDTH+1], PLAYER
	
	; Ensures that the starting area surrounding the player is set to empty
	; The two lines below can also be changed by the potential update noted in line 96
	mov BYTE PTR map[MAP_WIDTH+2], EMPTY
	mov BYTE PTR map[(MAP_WIDTH*2)+1], EMPTY


;Randomly selects a valid pos for the special block
SpecialBlockPos:


	mov eax, MAP_WIDTH-2
	call RandomRange
	inc eax
	mov specialX, eax


	mov eax, MAP_HEIGHT-2
	call RandomRange
	inc eax
	mov specialY, eax


	; Avoid certain areas where the player spawns and around the player spawn
	cmp specialY, 2
	jg PlaceSpecialBlock

	
	cmp specialX, 2
	jle SpecialBlockPos


PlaceSpecialBlock:


	; Calculate map index and place the special block
	mov eax, specialY
	imul eax, MAP_WIDTH
	add eax, specialX

	mov BYTE PTR map[eax], SPECIAL_BLOCK

	call InitEnemy


	pop esi
	pop edi
	pop ebx
	pop eax


	ret

GenMap ENDP


; Displays the entire map using a variety of colors for different tile types
DisplayMap PROC

	push esi
	push ebx
	push edi


	mov dh, 0
	mov dl, 0
	Call Gotoxy
	; ESI points to the start of the map array
	mov esi, OFFSET map

	; EBX tracks the number of rows remaining
	mov ebx, MAP_HEIGHT


MapR:


	; Saves the start position of the curr map row
	mov rowS, esi

	; This makes each map tile occupy two console rows (this can look weird on different consoles due to a user changing what their console looks like)
	; The default settings for a console are highly recommended to play this version of Bomberman in the best quality (that we know of :P )
	mov ecx, 2


DrawRow:
	

	; Resets ESI to the start of the curr map row
	mov esi, rowS

	; EDI tracks the number of col remaining
	mov edi, MAP_WIDTH


MapC:


	; Read the current tile
	mov dl, [esi]


	; Color selection for the right tile
	cmp dl, WALL
	je DrawWall


	cmp dl, BLOCK
	je DrawBlock


	cmp dl, PLAYER
	je DrawPlayer


	cmp dl, SPECIAL_BLOCK
	je DrawSpecialBlock

	
	cmp dl, EXIT_TILE
	je DrawExit


	; Floor/empty space
	; https://kommodo.ai/i/6PSgOykpkPL3MA4wKhxv
	; This link is safe I promise
	mov eax, 08h
	jmp DrawTile

DrawWall:


	mov eax, 07h
	jmp DrawTile


DrawBlock:


	mov eax, 0Eh
	jmp DrawTile


DrawPlayer:


	mov eax, 0Ah
	jmp DrawTile


DrawSpecialBlock:


	mov eax, 0Eh
	jmp DrawTile


DrawExit:


	mov eax, 05h
	jmp DrawTile


DrawTile:

	
	; Sets the text color
	call SetTextColor

	; Not once, not twice, not thrice, but four times
	mov al, 219
	call WriteChar
	call WriteChar
	call WriteChar
	call WriteChar

	; Moves to the next map col
	inc esi
	dec edi

	jnz MapC

	; Move to the next console row
	call Crlf


	loop DrawRow


	; Moves to the next map row
	mov esi, rowS
	add esi, MAP_WIDTH

	dec ebx
	jnz MapR

	; Restores the default console colors
	mov eax, 07h
	call SetTextColor

	pop edi
	pop ebx
	pop esi

	cmp enemyActive, 1
	jne NoEnemyD

	movzx eax, enemyX
	movzx ebx, enemyY
	INVOKE DrawSingleTile, eax, ebx, 'E'

NoEnemyD:




	ret


DisplayMap ENDP


; Changes the char stored at a specific map array index
PUBLIC UpdateTile


UpdateTile PROC, tileIndex:DWORD, newTile:DWORD


		; Loads the map index and the new tile char
		mov eax, tileIndex
		mov edx, newTile


		; Replaces the existing char in the map array
		mov map[eax], dl


		ret


UpdateTile ENDP


; Draws one tile and not the whole map
; This is because if we were to update the map every single time there was an action there would be too much movement and procceses 
PUBLIC DrawSingleTile


DrawSingleTile PROC, tileX:DWORD, tileY:DWORD, tileChar:DWORD


	push eax
	push edx

	; Selects the color based on the tile char
	mov eax, 08h

	
	cmp tileChar, WALL
	je TileWall


	cmp tileChar, BLOCK
	je TileBlock


	cmp tileChar, PLAYER
	je TilePlayer


	cmp tileChar, 'B'
	je TileBomb

	cmp tileChar, 'E'
	je TileEnemy

	cmp tileChar, POWER_UP
	je TilePowerUp

	cmp tileChar, SPECIAL_BLOCK
	je TileSpecialBlock

	cmp tileChar, BLAST
	je TileBlast

	cmp tileChar, EXIT_TILE
	je TileExit


	jmp TileDraw


TileWall:


	mov eax, 07h
	jmp TileDraw


TileBlock:


	mov eax, 0Eh
	jmp TileDraw


TilePlayer:


	mov eax, 0Ah
	jmp TileDraw

TilePowerUp:

	; placeholder while figuring out colors
    mov eax, 0Bh
	jmp TileDraw

TileBomb:


	mov eax, 00h
	jmp TileDraw

TileEnemy:
	mov eax, 01h
	jmp TileDraw

TileBlast:
	mov eax, 0Ch
	jmp TileDraw


TileSpecialBlock:


	mov eax, 0Eh
	jmp TileDraw


TileExit:


	mov eax, 5h
	jmp TileDraw


TileDraw:


	; Applies the correct text color
	call SetTextColor


	; Calculates the console portion of the tile
	mov eax, tileX
	imul eax, 4
	mov dl, al


	mov eax, tileY
	imul eax, 2
	mov dh, al


	call GoToXY


	; Draws the first row of the tile
	mov al, 219
	mov ecx, 4
Drawt:
	call WriteChar
	loop Drawt


	; Moves down one console row
	mov eax, tileX
	imul eax, 4
	mov dl, al


	mov eax, tileY
	imul eax, 2
	inc eax
	mov dh, al

	call GoToXY


	; Draws the second row (because again we have thick tiles)
	mov al, 219
	mov ecx, 4
Drawb:
	call WriteChar
	loop Drawb


	; Restores default console color
	mov eax, 07h
	call SetTextColor


	pop edx
	pop eax


	ret 

DrawSingleTile ENDP


PUBLIC InitEnemy

InitEnemy PROC

	push ebx

	mov enemyActive, 0

	mov eax, MAP_WIDTH-2
	call RandomRange
	inc eax
	mov ebx, eax

	mov eax, MAP_HEIGHT-2
	call RandomRange
	inc eax
	mov enemyY, al

	imul eax, MAP_WIDTH
	add eax, ebx

	cmp map[eax], EMPTY
	jne EnemyDone

	mov enemyX, bl
	mov enemyActive, 1

EnemyDone:
	
	pop ebx

	ret

InitEnemy ENDP


InitPathSearch PROC

	; Queue of doom and despair
	; Most of the code for the queue was found as an example of how to implement one in assembly, I still had to tweak a lot in order to fix it for this program

    pushad

    mov pathH, 0
    mov pathT, 0

    mov ecx, MAP_WIDTH * MAP_HEIGHT
    mov edi, OFFSET pathVisited
    mov al, 0
	; First time I remember using STOSB
	; edit: it blew up
    rep stosb

    movzx eax, enemyY
    imul eax, MAP_WIDTH
    movzx ebx, enemyX
    add eax, ebx

    mov pathQ[0], eax
    mov pathVisited[eax], 1
	mov pathFirstStep[eax*4], -1

    mov pathT, 1

    popad
    ret
InitPathSearch ENDP

AddPathN PROC

    pushad

    cmp pathVisited[eax], 1
    je NeighborDone

    cmp map[eax], EMPTY
    je NeighborValid


    cmp map[eax], PLAYER
    jne NeighborDone

NeighborValid:


    mov pathVisited[eax], 1
    mov ecx, pathT
    mov pathQ[ecx*4], eax

    mov pathFirstStep[eax*4], ebx
    inc pathT

NeighborDone:


    popad
    ret

AddPathN ENDP

Explore PROC

; recieves map index in eax
; checks tile above
; adds to q
; barbecue sauce
	
	pushad

    mov esi, eax

    cmp esi, MAP_WIDTH
    jb ExploreUpDone

    mov eax, esi
    sub eax, MAP_WIDTH
    mov ebx, pathFirstStep[esi*4]
    cmp ebx, -1
    jne ExploreUpAdd
    mov ebx, eax

ExploreUpAdd:

    call AddPathN

ExploreUpDone:
    mov eax, esi
    xor edx, edx
    mov ecx, MAP_WIDTH
    div ecx
    cmp edx, MAP_WIDTH-1
    je ExploreRightDone

    lea eax, [esi+1]
    mov ebx, pathFirstStep[esi*4]
    cmp ebx, -1
    jne ExploreRightAdd
    mov ebx, eax

ExploreRightAdd:
    call AddPathN

ExploreRightDone:

; now that I have two directions done this actually becomes easy for two seconds

    mov eax, esi
    add eax, MAP_WIDTH
    cmp eax, MAP_WIDTH * MAP_HEIGHT
    jae ExploreDownDone

    mov ebx, pathFirstStep[esi*4]
    cmp ebx, -1
    jne ExploreDownAdd
    mov ebx, eax

ExploreDownAdd:
    call AddPathN

ExploreDownDone:
   
    mov eax, esi
    xor edx, edx
    mov ecx, MAP_WIDTH
    div ecx
    cmp edx, 0
    je ExploreLeftDone

    lea eax, [esi-1]
    mov ebx, pathFirstStep[esi*4]
    cmp ebx, -1
    jne ExploreLeftAdd
    mov ebx, eax

ExploreLeftAdd:
    call AddPathN

ExploreLeftDone:

	popad

	ret

Explore ENDP

EnemyPath PROC


    pushad

    call InitPathSearch

    movzx eax, yPos
    imul eax, MAP_WIDTH
    movzx ebx, xPos
    add eax, ebx
    mov pathTarget, eax

    mov pathRes, -1

SearchLoop:
    mov eax, pathH
    cmp eax, pathT
    jae SearchDone

    mov esi, pathQ[eax*4]
    inc pathH

    cmp esi, pathTarget
    je PathFound

    mov eax, esi
    call Explore
    jmp SearchLoop

PathFound:
    mov eax, pathFirstStep[esi*4]
    mov pathRes, eax

SearchDone:

    popad


    ret

EnemyPath ENDP

PUBLIC MoveEnemy

MoveEnemy PROC

	pushad
	cmp enemyActive, 1
	jne MoveComplete

	mov al, xPos
	cmp al, enemyX
	jne EnemyMoveCheck

	mov al, yPos
	cmp al, enemyY
	jne EnemyMoveCheck

	mov finish, 1
	jmp MoveComplete

EnemyMoveCheck:

	call EnemyPath

	cmp pathRes, -1
	je MoveComplete

	movzx eax, enemyY
	imul eax, MAP_WIDTH
	movzx ebx, enemyX
	add eax, ebx

	mov edx, pathRes
	sub edx, eax
	mov ebx, edx

	je EnemyChaseUpDown
	ja EnemyChaseLeft
	mov ebx, 1
	jmp EnemyDirectionC

EnemyChaseLeft:
	mov ebx, -1
	jmp EnemyDirectionC

EnemyChaseUpDown:
	movzx eax, enemyY
	movzx edx, yPos
	cmp eax, edx
	je MoveComplete
	ja EnemyChaseUp
	mov ebx, MAP_WIDTH
	jmp EnemyDirectionC

EnemyChaseUp:
	mov ebx, -MAP_WIDTH

EnemyDirectionC:

	movzx eax, enemyY
	imul eax, MAP_WIDTH
	movzx esi, enemyX
	add eax, esi

	add eax, ebx

	;check if enemy is hitting p

	push eax
	movzx edi, xPos
	movzx edx, yPos
	imul edx, MAP_WIDTH
	add edi, edx
	pop eax

	cmp eax, edi
	jne CheckEnemyTile

	mov finish, 1
	jmp MoveComplete

CheckEnemyTile:

	cmp map[eax], EMPTY
	jne MoveComplete

	push eax

	movzx eax, enemyX
	movzx edx, enemyY
	INVOKE DrawSingleTile, eax, edx, EMPTY

	pop eax
	xor edx, edx
    mov ebx, MAP_WIDTH
    div ebx
    mov enemyY, al
    mov enemyX, dl

    movzx eax, enemyX
    movzx edx, enemyY
    INVOKE DrawSingleTile, eax, edx, 'E'

MoveComplete:

	popad
	ret

MoveEnemy ENDP

END
