DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

source "$DIR/lib/common.sh"
source "$DIR/lib/sql/sql_common.sh"
source "$DIR/lib/sql/sql_where.sh"
source "$DIR/lib/sql/sql_db.sh"
source "$DIR/lib/sql/sql_shell.sh"
source "$DIR/lib/sql/tables/sql_ddl.sh"
source "$DIR/lib/sql/tables/sql_insert.sh"
source "$DIR/lib/sql/tables/sql_select.sh"
source "$DIR/lib/sql/tables/sql_update.sh"
source "$DIR/lib/sql/tables/sql_delete.sh"

CURRENT_DB=""
CURRENT_DB_NAME=""

case "$1" in
    "")
        sql_shell
        ;;
    -f|--file)
        if [[ ! -f "$2" ]]
        then
            echo "File not found: $2"
            exit 1
        fi
        sql_shell < "$2"
        ;;
    *)
        echo "Usage: ./dbms_sql.sh [-f file.sql]"
        exit 1
        ;;
esac
