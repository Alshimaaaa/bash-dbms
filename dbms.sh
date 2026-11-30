
#!/bin/bash

# Load project files
source ./lib/common.sh
source ./lib/db_menu.sh
source ./lib/table_menu.sh
type table_menu


PS3="Select a number: "

while true
do
    COLUMNS=1

    select opt in "Create DB" "List DBs" "Connect to a DB" "Drop DB" "Exit"
    do
        case "$opt" in

            "Create DB")
                create_db
                ;;

            "List DBs")
                list_dbs
                ;;

            "Connect to a DB")
                connect_db
                ;;

            "Drop DB")
                drop_db
                ;;

            "Exit")
                exit 0
                ;;

            *)
                echo "Invalid option"
                ;;
        esac

        break
    done
done
