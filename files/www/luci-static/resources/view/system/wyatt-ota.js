'use strict';
'require view';
'require rpc';
'require ui';
'require poll';
'require dom';

const releases = 'https://github.com/Wyatt323/OPENWRT_x86_64/releases';
const method = (method, params = []) => rpc.declare({ object: 'luci.wyatt-ota', method, params, reject: true });
const status = method('status');
const check = method('check');
const clearImage = method('clear');
const download = method('download', [ 'tag', 'sha256' ]);
const install = method('install', [ 'tag', 'sha256', 'keep' ]);

const busy = {
	checking: '正在检查 GitHub Releases…',
	downloading: '正在下载固件…',
	verifying: '正在校验 SHA-256 和镜像兼容性…',
	confirming: '正在复核即将刷写的固件，请勿断电…',
	flashing: '正在刷写固件，设备将自动重启。请勿断电！'
};

function link(url, label) {
	return E('a', { href: url, target: '_blank', rel: 'noopener noreferrer' }, [ label ]);
}

function row(label, value) {
	return E('tr', { 'class': 'tr' }, [
		E('td', { 'class': 'td left', width: '25%' }, [ label ]),
		E('td', { 'class': 'td left', style: 'overflow-wrap:anywhere' }, [ value ])
	]);
}

function mib(bytes) {
	return (bytes / 1048576).toFixed(1) + ' MiB';
}

return view.extend({
	handleSaveApply: null,
	handleSave: null,
	handleReset: null,

	load() { return status(); },

	async run(action, ...args) {
		try {
			const data = await action(...args);
			if (data.error)
				throw new Error(data.error);
			this.update(data);
		}
		catch (err) {
			ui.addNotification(null, E('p', {}, [ err.message ]), 'error');
			const state = await L.resolveDefault(status(), null);
			if (state) this.update(state);
		}
	},

	confirmFlash(data) {
		const keep = E('input', { type: 'checkbox', checked: true });
		const warning = E('p', { 'class': 'alert-message warning' });
		const updateWarning = () => {
			warning.textContent = keep.checked
				? '仅保留 sysupgrade 支持的配置，不会保留自行安装的软件包。'
				: '将清除当前配置！重启后请连接默认管理地址 192.168.3.201。';
		};
		keep.addEventListener('change', updateWarning);
		updateWarning();
		ui.showModal('确认刷写固件', [
			E('p', {}, [ `${data.current} → ${data.tag}（${data.boot}）` ]),
			E('p', { style: 'overflow-wrap:anywhere' }, [ data.name ]),
			E('p', {}, [ '将写入系统盘并自动重启。分区布局变化可能覆盖其他分区，请先备份重要数据。刷写期间切勿断电。' ]),
			E('label', {}, [ keep, ' 保留当前配置' ]), warning,
			E('div', { 'class': 'right' }, [
				E('button', { 'class': 'btn', click: ui.hideModal }, [ '取消' ]), ' ',
				E('button', { 'class': 'btn cbi-button-negative important', click: () => {
					ui.hideModal();
					this.host = keep.checked ? window.location.host : '192.168.3.201';
					return this.run(install, data.tag, data.sha256, keep.checked);
				} }, [ '确认升级并重启' ])
			])
		]);
	},

	update(data) {
		const phase = data.phase || 'idle';
		const message = busy[phase] || data.message || data.error || ({
			idle: '点击“检查更新”获取最新 Minimalist 极简版。',
			latest: data.current === data.tag ? '当前已是最新版本。' : '本机版本较新，不提供降级。',
			available: '发现新版本。下载并校验后，还需手动确认刷写。',
			ready: 'SHA-256 和 sysupgrade 兼容性检查已通过，可以升级。'
		})[phase];
		const rows = [
			row('当前版本', data.current || '未知'),
			row('启动方式', data.boot || '未知'),
			row('更新来源', link(releases, 'Wyatt323/OPENWRT_x86_64 · Minimalist')),
			row('发布版本', data.tag ? link(`${releases}/tag/minimalist-${encodeURIComponent(data.tag)}`, data.tag) : '—')
		];
		if (data.name) rows.push(row('固件文件', data.name));
		if (data.size) rows.push(row('文件大小', mib(data.size)));
		if (data.sha256) rows.push(row('SHA-256', data.sha256));
		if (phase === 'downloading') {
			rows.push(row('下载进度', E('div', {}, [
				E('progress', { max: data.size, value: data.downloaded }),
				` ${mib(data.downloaded)} / ${mib(data.size)}`
			])));
		}

		const buttons = [];
		const button = (label, style, handler) => buttons.push(' ', E('button', {
			'class': `btn cbi-button ${style}`, click: ui.createHandlerFn(this, handler)
		}, [ label ]));
		if (L.hasViewPermission() && !busy[phase]) {
			if (phase === 'ready') {
				button('删除已下载固件', 'cbi-button-reset', () => this.run(clearImage));
				button('刷写固件…', 'cbi-button-negative important', () => this.confirmFlash(data));
			}
			else {
				button('检查更新', 'cbi-button-action', () => this.run(check));
				if (phase === 'available')
					button('下载并校验', 'cbi-button-apply', () => this.run(download, data.tag, data.sha256));
			}
		}
		dom.content(this.panel, [
			E('table', { 'class': 'table' }, rows),
			E('p', { 'class': busy[phase] ? 'spinning' : (phase === 'error' || data.error ? 'alert-message error' : '') }, [ message ]),
			E('div', { 'class': 'right' }, buttons)
		]);
		this.phase = phase;
		if (busy[phase]) poll.add(this.refresh, 2);
		else poll.remove(this.refresh);
	},

	render(data) {
		this.panel = E('div', { 'class': 'cbi-section' });
		this.refresh = async () => {
			try {
				this.update(await status());
			}
			catch (err) {
				if (this.phase !== 'confirming' && this.phase !== 'flashing') {
					this.panel.querySelector('.spinning').textContent = '暂时无法读取进度，正在重试…';
					return;
				}
				poll.remove(this.refresh);
				ui.showModal('等待设备重新连接', [
					E('p', { 'class': 'spinning' }, [ '与设备的连接已中断，正在等待重启。请勿断电。' ])
				]);
				ui.awaitReconnect(this.host || window.location.host);
			}
		};
		this.update(data);
		return E('div', {}, [
			E('h2', {}, [ '固件在线更新' ]),
			E('p', { 'class': 'cbi-section-descr' }, [ '仅适用于本仓库 Minimalist 极简版的 x86/64 SquashFS 固件。升级前请先',
				link(L.url('admin', 'system', 'flash'), '备份配置'), '。' ]),
			this.panel
		]);
	}
});
