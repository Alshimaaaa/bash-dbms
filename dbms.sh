
#!/bin/bash
source ./lib/common.sh
source ./lib/db_menu.sh
source ./lib/table_menu.sh
source ./lib/tables/ddl.sh
source ./lib/tables/insert.sh
source ./lib/tables/update.sh
source ./lib/tables/select.sh
source ./lib/tables/delete.sh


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
