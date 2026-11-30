
#!/bin/bash

table_menu(){
    while true
    do
        echo ""
        echo "Connected Database: $(basename "$CURRENT_DB")"
        echo "1) Create Table"
        echo "2) List Tables"
        echo "3) Drop Table"
        echo "4) Back to Main Menu"

        read -r -p "Choose an option: " choice

        case "$choice" in
            1)
                echo "Create Table selected"
                ;;

            2)
                echo "List Tables selected"
                ;;

            3)
                echo "Drop Table selected"
                ;;

            4)
                return
                ;;

            *)
                echo "Invalid option"
                ;;
        esac
    done
}
