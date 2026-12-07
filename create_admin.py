"""Create or reset a login account:  python create_admin.py <username> "<Full Name>"  """
import getpass
import sys

from werkzeug.security import generate_password_hash

from app import x

if len(sys.argv) < 3:
    sys.exit('Usage: python create_admin.py <username> "<Full Name>"')
username, full_name = sys.argv[1], sys.argv[2]
pw = getpass.getpass("Password (min 10 chars): ")
if len(pw) < 10 or pw != getpass.getpass("Repeat password: "):
    sys.exit("Password too short or does not match.")
x("""INSERT INTO command_users (username, password_hash, full_name) VALUES (%s,%s,%s)
     ON DUPLICATE KEY UPDATE password_hash = VALUES(password_hash), full_name = VALUES(full_name)""",
  (username, generate_password_hash(pw), full_name))
print(f"Account '{username}' saved.")
