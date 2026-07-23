// Real-time chat: REST persists outgoing messages and SignalR delivers incoming messages.
function initChat(opts) {
    var chamadoId = opts.chamadoId, meuPapel = opts.meuPapel, meuNome = opts.meuNome, sendUrl = opts.sendUrl;
    var $msgs = $('#chat-msgs');

    function esc(s) { return $('<div>').text(s == null ? '' : s).html(); }
    function append(m) {
        var mine = m.autorPapel === meuPapel ? ' mon-msg-mine' : '';
        var html = '<div class="mon-msg mon-msg-' + esc(m.autorPapel) + mine + '">' +
            '<div class="mon-msg-meta">' + esc(m.autorNome) + ' · ' + esc(m.enviadaEm) + '</div>' +
            '<div class="mon-msg-body">' + esc(m.corpo) + '</div></div>';
        $msgs.append(html);
        $msgs.scrollTop($msgs[0].scrollHeight);
    }

    var hub = $.connection.chatHub;
    hub.client.novaMensagem = function (m) { append(m); };
    hub.client.chamadoEncerrado = function () { $('#chat-form').remove(); $('#chat-encerrado').show(); };
    $.connection.hub.start()
        .done(function () { hub.server.entrar(chamadoId); })
        .fail(function () { console.warn('SignalR indisponivel; recarregue para ver novas mensagens'); });

    $('#chat-form').on('submit', function (e) {
        e.preventDefault();
        var corpo = ($('#chat-input').val() || '').trim();
        if (!corpo) return;
        $('#chat-input').val('');
        $.post(sendUrl, { id: chamadoId, corpo: corpo, nome: meuNome });
    });

    if ($msgs.length) { $msgs.scrollTop($msgs[0].scrollHeight); }
}
