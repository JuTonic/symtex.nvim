import sys
import socket
import threading
from sympy import *
from sympy.parsing.latex import parse_latex
from typing import NamedTuple, TypeVar, Generic


# ── Plug in result implementation ─────────────────────────────────────
T = TypeVar("T", default=str)
V = TypeVar("V", default=str)
class Ok(NamedTuple, Generic[T]): value: T
class Err(NamedTuple, Generic[V]):
    error: V
Result = Ok[T] | Err[V]


# ── Defining common symbols for sympy implementation ──────────────────
x, y, z, t = symbols('x y z t')
k, m, n = symbols('k m n', integer=True)
f, g, h = symbols('f g h', cls=Function)

# force libraries load to speed up consequetive runs 
_ = parse_latex(r"\int\frac{d}{dx}sin(log(x^2))dx").doit() 


# ── Evaluation Functions ──────────────────────────────────────────────
def evaluate_latex(latex_raw: str) -> Result[Expr, str]:
    try:
        expr = parse_latex(latex_raw, strict=True)
        if not expr or not isinstance(expr, Expr):
            return Err("Failed to parse latex expression")
        result = expr.doit()
        return Ok(result)
    except Exception as e:
        return Err(str(e))

def evaluate_sympy(expr_raw: str) -> Result[Expr, str]:
    try:
        expr = eval(expr_raw)
        if not isinstance(expr, Expr):
            return Err("Evaluated object is not a SymPy expression")
        return Ok(expr)
    except Exception as e:
        return Err(str(e))


# ── Line Parsing Logic ────────────────────────────────────────────────
LATEX_PREFIX = "latex:"
SYMPY_PREFIX = "sympy:"
def parse_line(line: str) -> Result[Expr, str]:
    line = line.strip()
    if line.startswith(LATEX_PREFIX):
        latex_raw = line[len(LATEX_PREFIX):].strip()
        if latex_raw == "":
            return Err("Empty latex expression")
        return evaluate_latex(latex_raw)

    elif line.startswith(SYMPY_PREFIX):
        expr_raw = line[len(SYMPY_PREFIX):].strip()
        if expr_raw == "":
            return Err("Empty sympy expression")
        return evaluate_sympy(expr_raw)

    else:
        return Err(f"Invalid prefix. Use '{LATEX_PREFIX}' or '{SYMPY_PREFIX}'.")


ERROR_PREFIX = "Err:"
def line_to_response(line: str) -> str:
    result = parse_line(line)

    if isinstance(result, Ok):
        return str(latex(result.value))
    else: return ERROR_PREFIX + str(result.error)


# ── TCP logic ─────────────────────────────────────────────────────────
def handle_tcp_client(conn: socket.socket):
    try:
        data = conn.recv(4096)
        if not data:
            return
        line = data.decode().strip()

        conn.sendall((line_to_response(line) + "\n").encode())
    except Exception as e:
        try:
            conn.sendall((ERROR_PREFIX + str(e) + "\n").encode())
        except:
            pass  # connection may already be closed
    finally:
        conn.close()


PORT_PREFIX = "Port:" 
def start_tcp_server(host: str = "127.0.0.1", port: int = 0):
    server = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    server.bind((host, port))
    _, actual_port = server.getsockname()
    print(PORT_PREFIX + str(actual_port), file=sys.stderr, flush=True)
    server.listen()

    while True:
        conn, _ = server.accept()
        handle_tcp_client(conn)

# ── Start TCP server ──────────────────────────────────────────────────
threading.Thread(target=start_tcp_server, daemon=True).start()

# ── Main Loop ─────────────────────────────────────────────────────────
for line in sys.stdin:
    try:
        if not line:
            print("No line :(", flush=True)
            break
        print(line_to_response(line), flush=True)
    except KeyboardInterrupt:
        break
    except Exception as e:
        print(ERROR_PREFIX + f"{e}", flush=True)
