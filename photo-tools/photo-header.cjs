const fs=require('fs');
if(require('crypto').createHash('sha256').update(fs.readFileSync('Photo/CreatePipelineState_3893-4633.dxbc')).digest('hex')!=='0fd0945f75d7dcb2a8f84c1c10eb32bc03b6c0d0f5e92e47b64eeeca9dc428c8')throw Error('Wrong photo shader');
fs.mkdirSync('build',{recursive:true});
fs.writeFileSync('build/gt7-photo.inc','static const unsigned char kPhotoPS[]={'+[...fs.readFileSync('preview.bin')].join(',')+'};');
