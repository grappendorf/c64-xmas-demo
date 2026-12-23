import socket,time,sys
s=socket.create_connection(('localhost',6510))
def cmd(c):
    s.sendall((c+"\n").encode()); time.sleep(0.4)
    data=b''
    s.settimeout(0.4)
    try:
        while True:
            d=s.recv(65536)
            if not d: break
            data+=d
    except Exception: pass
    return data.decode(errors='replace')
for c in sys.argv[1:]:
    print(cmd(c))
cmd("quit")
