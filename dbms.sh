#!/bin/bash

source ./lib/common.sh
source ./lib/db_menu.sh

PS3="Select a number: " 
while true
do
COLUMNS=1
select opt in "Create DB" "List DBs" "Connect to a DB" "Drop DB" "Exit"
do 
case "$opt" in
"Exit")
exit;;
"Create DB")
create_db;;
"List DBs")
list_dbs;;
"Connect to a DB")
echo blaa;;
"Drop DB")
echo blaa;;
*)
echo "invalid option";;
esac
break
done
done
