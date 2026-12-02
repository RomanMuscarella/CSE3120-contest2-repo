INCLUDE Irvine32.inc 
INCLUDE Bomberman.inc 

.stack 4096

;Makes finish accessible to other asm files
PUBLIC finish

.data

; Startup message
startMessage BYTE "Press W to begin",0

; Timer message
timerMessage BYTE "Time: ", 0

; Score message
scoreMessage BYTE "Score: ", 0

; High Score Message
highScoreMessage BYTE "High Score: ", 0

; End game messages
gameOverMessage BYTE "GAME OVER!", 0
victoryMessage BYTE "Level Complete!",0
restartMessage BYTE "Press R to restart or Q to quit",0

; Tracks time when the current level starts
gameStartTime DWORD 0

; Tracks time remaining in seconds
remainingTime DWORD 120

;This will make our displayed time run a whole lot smoother
remDisplayTime DWORD 0FFFFFFFFh

; Variables we will use to keep track of the player
xPos BYTE 0
yPos BYTE 0
map BYTE (MAP_WIDTH * MAP_HEIGHT) DUP(?)

; Keeps track of the Player's score
score WORD 0
highScore WORD 0

; Indicates whether the game has ended
finish BYTE 0

; Keeps track of if the player has a power up
; NOTE: I want powers to last 15 seconds, I plan on making that change later
power BYTE 0

.code

main PROC

    ; Initialize random number generator for map generation
    call Randomize


StartGame:


    ; Reset game
    mov finish, 0
    mov xPos, 1
    mov yPos, 1


    ; Reset any rogue bombs
    call ResetBombState

; Begin the game
Begin:
    
    ; Clears the start screen
    call clrscr

    ; Generates a new map and inits player pos
    call GenMap


    mov xPos, 1
    mov yPos, 1
     
    ; Displays the randomly generated map
    call DisplayMap

    ; Record starting time of the level
    call GetMseconds
    mov gameStartTime, eax

    mov dh,1
    mov dl, 82
    call GoToXY

    mov edx, OFFSET highScoreMessage
    call WriteString

    movzx eax, highScore
    call WriteDec
    mov al, ' '
    call WriteChar

Game:

    ; Reads the player input
    call GetMove

    ; processes bomb countdown after a successful movement
    cmp al, 1
    jne CheckFinish

  

CheckFinish:

     call ProcessTurn

    ; Calculate time in ms
    call GetMseconds
    sub eax, gameStartTime

    cmp power, 0
    je calcTime
    dec power
    calcTime:
    ; Calculate the remaining time
    cmp eax, LEVEL_TIME
    jae TimeExpired
    mov ecx, LEVEL_TIME
    sub ecx, eax
    mov eax, ecx
    xor edx, edx
    mov ecx, 1000
    div ecx
    mov remainingTime, eax
    jmp TimeUpdated

TimeExpired:
    mov remainingTime, 0
    mov finish, 1

TimeUpdated:

 
     ; Only display timer when the value changes
    mov eax, remainingTime
    cmp eax, remDisplayTime
    je TimerDisplayed

    mov remDisplayTime, eax

    mov dh, 0
    mov dl, 102
    call GoToXY

    mov edx, OFFSET timerMessage
    call WriteString

    mov eax, remainingTime
    call WriteDec
    mov al, ' '
    call WriteChar

    ; Displays the player's score
    mov dh, 1
    mov dl, 102 
    call GoToXY
    mov edx, OFFSET scoreMessage
    call WriteString

    movzx eax, score
    call WriteDec
    mov al, ' '
    call WriteChar

    
TimerDisplayed:

    ; Checks whether player lost or beat the game
    cmp finish, 1
    je GameEnd


    ; Check if player found the exit
    cmp finish, 2
    je Victory


    jmp Game


Victory:
    
    INVOKE Beep, 523, 150
    INVOKE Beep, 659, 150
    INVOKE Beep, 784, 150
    INVOKE Beep, 1047, 300
    INVOKE Beep, 784, 150
    INVOKE Beep, 1047, 500

    call Clrscr

    mov dh, 15
    mov dl, 55
    call GoToXY

    add score, 250
    mov eax, remainingTime
    add score, ax

    mov edx, OFFSET victoryMessage
    call WriteString


    jmp EndScreen


GameEnd:


    call Clrscr

    mov dh, 12
    mov dl, 55
    call GoToXY

    ; Reset score to 0 upon losing
    mov ax, highScore
    mov bx, score
    cmp score, ax
    jl reset
    mov highScore, bx

    reset:
    mov score, 0
    
    mov edx, OFFSET gameOverMessage
    call WriteString


    jmp EndScreen


EndScreen:


    ; Display restart and quit options
    mov dh, 14
    mov dl, 45
    call GoToXY


    mov edx, OFFSET restartMessage
    call WriteString


Options:


    call ReadChar
    and al, 0dfh


    cmp al, 'R'
    je StartGame


    cmp al, 'Q'
    je ExitGame


    jmp Options


ExitGame:


    ; exits the game = Equivalent to EXITPROCESS
    exit
    
    

main ENDP

END main
