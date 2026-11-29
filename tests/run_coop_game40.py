#!/usr/bin/env python3
"""Launch four real Godot main scenes. Only this runner's own child PIDs are stopped."""
import argparse,json,pathlib,subprocess,time,sys,shutil
p=argparse.ArgumentParser();p.add_argument('--directory');p.add_argument('--port',type=int,default=27743);p.add_argument('--timeout',type=float,default=130);p.add_argument('--native-host',action='store_true');p.add_argument('--transport',choices=['direct','relay'],default='direct');p.add_argument('--impaired',action='store_true');p.add_argument('--reconnect',action='store_true');p.add_argument('--mixed-save-io',action='store_true');p.add_argument('--godot');p.add_argument('--main-pack');a=p.parse_args()
root=pathlib.Path(__file__).resolve().parents[1]
run=pathlib.Path(a.directory or f'/tmp/homeward-coop40-game-{int(time.time())}');run.mkdir(parents=True,exist_ok=True)
godot=pathlib.Path(a.godot).resolve() if a.godot else root/'.tools/Godot.app/Contents/MacOS/Godot';children=[];handles=[]
project=run/'empty_project' if a.main_pack else root
project.mkdir(exist_ok=True) if a.main_pack else None
peer_script='res://tests/test_coop_game40_peer.gd'
if a.main_pack:
 peer_script=str(run/'test_coop_game40_peer.gd');shutil.copy2(root/'tests/test_coop_game40_peer.gd',peer_script)
try:
 if a.transport=='relay':
  handle=(run/'relay.log').open('w');handles.append(handle)
  relay=subprocess.Popen([str(root/'.tools/Godot.app/Contents/MacOS/Godot'),'--headless','--path',str(root),'--log-file',str(run/'relay-engine.log'),'--script','res://services/relay/server.gd','--',f'--port={a.port}','--bind=127.0.0.1',f'--runtime={a.timeout+10}'],cwd=root,stdout=handle,stderr=subprocess.STDOUT);children.append(relay);time.sleep(.6)
 peers=[]
 for index in range(1,5):
  log=run/f'peer_{index}.log';handle=log.open('w');handles.append(handle)
  cmd=[str(godot),'--headless','--path',str(project),'--max-fps','60','--log-file',str(run/f'engine_{index}.log'),'--script',peer_script]+(['--main-pack',str(pathlib.Path(a.main_pack).resolve())] if a.main_pack else [])+['--',f'--directory={run}',f'--index={index}',f'--port={a.port}',f'--transport={a.transport}']
  if a.impaired:cmd.append('--impaired')
  if a.reconnect:cmd.append('--reconnect')
  if a.mixed_save_io:cmd.append('--mixed-save-io')
  if a.native_host and index==1:cmd.remove('--headless');cmd.extend(['--capture'])
  peer=subprocess.Popen(cmd,cwd=project,stdout=handle,stderr=subprocess.STDOUT);children.append(peer);peers.append(peer);time.sleep(.5)
 deadline=time.monotonic()+a.timeout
 while any(c.poll() is None for c in peers) and time.monotonic()<deadline:time.sleep(.25)
 results=[]
 for index,c in enumerate(peers,1):
  path=run/f'result_{index}.json';result=json.loads(path.read_text()) if path.exists() else {'index':index,'checks':0,'failures':['missing completion result']}
  result['exit_code']=c.poll();lines=(run/f'peer_{index}.log').read_text().splitlines();errors=[line for line in lines if line.startswith(('SCRIPT ERROR:','ERROR:')) and 'resources still in use at exit' not in line];result['engine_errors']=errors;result['script_errors']=len(errors);results.append(result)
 summary={'directory':str(run),'godot':str(godot),'main_pack':a.main_pack,'source_resources':not bool(a.main_pack),'mixed_save_io':a.mixed_save_io,'windows_native_execution':False,'checks':sum(r['checks'] for r in results),'failures':sum(len(r['failures'])+r['script_errors']+(r['exit_code'] not in (0,None)) for r in results),'peers':results}
 (run/'results.json').write_text(json.dumps(summary,ensure_ascii=False,indent=2));print(json.dumps(summary,ensure_ascii=False,indent=2));sys.exit(1 if summary['failures'] else 0)
finally:
 for c in children:
  if c.poll() is None:c.terminate()
 for c in children:
  try:c.wait(timeout=5)
  except subprocess.TimeoutExpired:c.kill();c.wait()
 for h in handles:h.close()
