///<reference path='http://code.jquery.com/jquery-1.9.1.js' />
///<reference path='https://code.angularjs.org/1.2.20/angular.js' />

//util objects

var input = {
    'telefone': $('input[name=TelefoneResidencial]'),
    'celular': $('input[name=Celular]'),
    'dataNascimento': $('input[name=DataNascimento]'),
    'rg': $('input[name=Rg]'),
    'cpf': $('input[name=Cpf]'),
    'cep': $('input[name=Cep]'),
    'logradouro': $('input[name=Logradouro]'),
    'numero': $('input[name=Numero]'),
    'bairro': $('input[name=Bairro]'),
    'cidade': $('input[name=Cidade]'),
    'estado': $('input[name=Estado]'),
    'foto': $('input[name=ArquivoFoto]')
}

var constant = {
    'MASK_TELEFONE': { 'mask': ['(99) 9999-9999'] },
    'MASK_CELULAR': { 'mask': ['(99) 9999-9999', '(99) 99999-9999'] },
    'MASK_CPF': { 'mask': '999.999.999-99' },
    'MASK_CEP': { 'mask': '99999-999' },
    'MASK_DATA': { 'mask': '99/99/9999' }
}

var mask = {
    'apply': function () {
        $(input.telefone).inputmask(constant.MASK_TELEFONE);
        $(input.celular).inputmask(constant.MASK_CELULAR);
        $(input.cpf).inputmask(constant.MASK_CPF);
        $(input.cep).inputmask(constant.MASK_CEP);
        $(input.dataNascimento).inputmask(constant.MASK_DATA);
    }
}

var button = {
    'atualizarPerfil': $(document).find('#atualizar-perfil'),
    'alterarImagem': $(document).find('.alterar-imagem'),
    'salvarFoto': $(document).find('#salvar-foto'),
    'cancelarFoto': $(document).find('#cancelar-foto')
}

var elements = {
    'trocarFoto': $(document).find('.lista-perfil'),
    'fotoPerfil': $(document).find('.img-user'),
    'fotoSessao': $(document).find('.img-circle'),
    'fotoCarregada': $(document).find('#visualizar-foto'),
    'buttonsFoto': $(document).find('#btn-foto'),
    'msg': $(document).find('#msg'),
    'load': $(document).find('.spinner')
}

var func = {
    'ctorEndereco': function (logradouro, estado, cidade, pais, bairro) {
        input.logradouro.val(logradouro);
        input.bairro.val(bairro);
        input.cidade.val(cidade);
        input.estado.val(estado);
    },
    'carregarImagem': function (e) {
        elements.buttonsFoto.show();
        elements.fotoCarregada.attr('data-ng-src', e.target.result);
        elements.fotoCarregada.attr('src', e.target.result);
    },
    'carregarImagemSalva': function (e) {
        elements.fotoPerfil.attr('data-ng-src', e.target.result);
        elements.fotoPerfil.attr('src', e.target.result);
        elements.fotoSessao.attr('data-ng-src', e.target.result);
        elements.fotoSessao.attr('src', e.target.result);
    },
    'configPerfil': function () {
        elements.trocarFoto.on('click', function () {
            button.salvarFoto.text('Salvar');
            button.salvarFoto.removeAttr('disabled');
            elements.buttonsFoto.hide();
            elements.msg.html('');
            elements.fotoCarregada.css('opacity', '100');
            elements.load.css('margin-top', '-200px');
            elements.load.hide();
        });

        elements.fotoCarregada.on('click', function () {
            input.foto.trigger('click');
        });

        button.cancelarFoto.on('click', function () {
            $(document).find('input[name=ArquivoFoto]').val('');
            elements.msg.html('');
            elements.buttonsFoto.hide();
            elements.load.hide();
            elements.fotoCarregada.attr('data-ng-src', util.imagemAntiga);
            elements.fotoCarregada.attr('src', util.imagemAntiga);
        });

        $(document).find('#modal-upload').on('hidden.bs.modal', function () {
            $(document).find('#Nome').focus();
        });

    }
}

var util = {
    'imagemAntiga': '',
    'erro': ''
}

//jquery onload and functions
$(function () {
    mask.apply();
    func.configPerfil();
});

//angular onload and functions
function usuarioController($scope, $http) {

    $http.get('/Usuario/ObterPerfilUsuarioAsync')
         .success(function (r) {
             $scope.perfilUsuario = r.PerfilUsuario;

             util.imagemAntiga = $scope.perfilUsuario.NomeFoto;

         });

    $scope.getEnderecoByCep = function () {
        if ($scope.perfilUsuario.Cep.length == 9 && $scope.perfilUsuario.Cep.indexOf('_') === -1) {
            //$http.get('http://labs.fiap.com.br/www2/fiap/net/ApiPortalAluno/Cep/Consultar/' + $scope.perfilUsuario.Cep.replace('-', ''))
            //     .success(function (r) {

            //         var endereco = r.Cep;

            //         if (endereco != null) {
            //             func.ctorEndereco(endereco.Tipo + ' ' + endereco.Logradouro, endereco.Uf, endereco.Localidade, 'Brasil', endereco.Bairro);
            //         } else {
            //             func.ctorEndereco('', '', '', '', '');
            //         }

            //     });

            $.ajax({

                url: 'http://www2.fiap.com.br/programas/net/ApiPortalAluno/Cep/Consultar/' + $scope.perfilUsuario.Cep.replace('-', ''),
                type: 'get',
                beforeSend: function () {
                    $(document).find('#Cep').attr('disabled', 'disabled');
                    $(document).find('#Logradouro').attr('disabled', 'disabled');
                    $(document).find('#Bairro').attr('disabled', 'disabled');
                    $(document).find('#Cidade').attr('disabled', 'disabled');
                    $(document).find('#Estado').attr('disabled', 'disabled');
                },
                success: function (r) {
                    var endereco = r.Cep;

                    if (endereco != null) {
                        func.ctorEndereco(endereco.Tipo + ' ' + endereco.Logradouro, endereco.Uf, endereco.Localidade, 'Brasil', endereco.Bairro);
                    } else {
                        func.ctorEndereco('', '', '', '', '');
                    }
                },
                complete: function () {
                    $(document).find('#Cep').removeAttr('disabled');
                    $(document).find('#Logradouro').removeAttr('disabled');
                    $(document).find('#Bairro').removeAttr('disabled');
                    $(document).find('#Cidade').removeAttr('disabled');
                    $(document).find('#Estado').removeAttr('disabled');
                }

            });
        }
    }

    $scope.uploadFile = function (file) {

        setTimeout(function () {

            $('body').find('.alert').fadeOut('slow');

        }, 8000);

        button.salvarFoto.text('Salvar');
        button.salvarFoto.removeAttr('disabled');
        elements.msg.html('');


        if (file && file.files[0]) {

            var extensao = file.files[0].type.replace('image/', '').toLowerCase();

            if ((extensao == 'jpg' || extensao == 'jpeg' || extensao == 'png') && file.files[0].size <= 1000000) {

                var reader = new FileReader();

                reader.onload = function (e) {

                    func.carregarImagem(e);

                    button.salvarFoto.on('click', function () {

                        button.salvarFoto.text('Salvando...');
                        button.salvarFoto.attr('disabled', 'disabled');
                        elements.msg.html('');

                        util.imagemAntiga = e.target.result;

                        var formData = new FormData();

                        formData.append('file', file.files[0]);

                        var xMLHttpRequest = new XMLHttpRequest()

                        xMLHttpRequest.onload = function (e) {
                            setTimeout(function () {

                                var r = JSON.parse(e.target.responseText);

                                var html = "";

                                if (r.resposta.substring(0, 8) == 'SUCCESS:') {
                                    $(document).find('input[name=ArquivoFoto]').val('');

                                    var path = '/UpDown/Intranet/Usuario/' + r.nomeFoto;

                                    $(document).find('input[name=NomeFoto]').val(path);

                                    html = '<div class="alert alert-success alert-dismissable"><i class="fa fa-check"></i><button type="button" class="close" data-dismiss="alert" aria-hidden="true">&times;</button>' + r.resposta.replace('SUCCESS:', '') + '</div>';
                                    elements.buttonsFoto.hide();
                                    elements.msg.html(html);
                                }

                                if (r.resposta.substring(0, 6) == 'ERROR:') {
                                    $(document).find('input[name=ArquivoFoto]').val('');
                                    html = '<div class="alert alert-danger alert-dismissable"><i class="fa fa-ban"></i><button type="button" class="close" data-dismiss="alert" aria-hidden="true">&times;</button>' + r.resposta.replace('ERROR:', '') + '</div>';
                                    elements.msg.html(html);
                                }

                            }, 1500);
                        };

                        xMLHttpRequest.onloadstart = function () {
                            elements.fotoCarregada.css('opacity', '0.40');
                            elements.load.css('margin-top', '-200px');
                            elements.load.show();
                        };

                        xMLHttpRequest.onloadend = function () {
                            setTimeout(function () {
                                elements.fotoCarregada.css('opacity', '100');
                                elements.load.css('margin-top', '-200px');
                                elements.load.hide();
                            }, 1500);
                        };

                        xMLHttpRequest.open('post', '/Usuario/AtualizarFotoAsync');
                        xMLHttpRequest.send(formData);

                        func.carregarImagemSalva(e);
                    });

                };

                reader.readAsDataURL(file.files[0]);

            }
            else {
                $(document).find('input[name=ArquivoFoto]').val('');
                elements.msg.html('<div class="alert alert-danger alert-dismissable"><i class="fa fa-ban"></i><button type="button" class="close" data-dismiss="alert" aria-hidden="true">&times;</button>Imagem inválida.</div>');
            }
        }
    }

}
