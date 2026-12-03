import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../services/api_service.dart';
import '../../services/session_service.dart';

class TarefasPsicologo extends StatefulWidget {
  const TarefasPsicologo({super.key});

  @override
  State<TarefasPsicologo> createState() => _TarefasPsicologoState();
}

class _TarefasPsicologoState extends State<TarefasPsicologo> {
  List<dynamic> tarefas = [];
  List<dynamic> pacientes = [];
  bool carregando = true;
  String? erro;
  int? tarefaOcupada;

  @override
  void initState() {
    super.initState();
    carregarDados();
  }

  Future<String> tokenValido() async {
    final token = await SessionService.getToken();
    if (token == null) throw Exception("Sessão não encontrada");
    return token;
  }

  Future<void> carregarDados() async {
    try {
      final token = await tokenValido();
      final resultados = await Future.wait([
        ApiService.listarTarefas(token),
        ApiService.listarPacientesPsicologo(token),
      ]);

      if (!mounted) return;

      setState(() {
        tarefas = resultados[0];
        pacientes = resultados[1];
        carregando = false;
        erro = null;
        tarefaOcupada = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        erro = e.toString().replaceFirst("Exception: ", "");
        carregando = false;
      });
    }
  }

  void mostrarMensagem(String texto) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(texto)),
    );
  }

  String nomePaciente(dynamic pacienteId) {
    for (final paciente in pacientes) {
      if (paciente["id"] == pacienteId) {
        return (paciente["nome"] ?? "Paciente").toString();
      }
    }

    return "Paciente #$pacienteId";
  }

  Future<void> abrirFormulario({Map<String, dynamic>? tarefa}) async {
    if (pacientes.isEmpty) {
      mostrarMensagem("Cadastre um paciente antes de criar tarefas.");
      return;
    }

    final dados = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => _FormularioTarefa(
        pacientes: pacientes,
        tarefa: tarefa,
      ),
    );

    if (dados == null) return;

    try {
      final token = await tokenValido();

      if (tarefa == null) {
        await _TarefasApi.cadastrarTarefa(dados, token);
      } else {
        await _TarefasApi.editarTarefa(tarefa["id"] as int, dados, token);
      }

      await carregarDados();

      if (!mounted) return;

      mostrarMensagem(
        tarefa == null ? "Tarefa criada!" : "Tarefa atualizada!",
      );
    } catch (e) {
      if (!mounted) return;

      mostrarMensagem(e.toString().replaceFirst("Exception: ", ""));
    }
  }

  Future<void> excluir(Map<String, dynamic> tarefa) async {
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Excluir tarefa"),
        content: Text("Deseja excluir \"${tarefa["nome"]}\"?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancelar"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Excluir"),
          ),
        ],
      ),
    );

    if (confirmou != true) return;

    try {
      final token = await tokenValido();

      setState(() {
        tarefaOcupada = tarefa["id"] as int;
      });

      await _TarefasApi.excluirTarefa(tarefa["id"] as int, token);
      await carregarDados();

      if (!mounted) return;

      mostrarMensagem("Tarefa excluída!");
    } catch (e) {
      if (!mounted) return;

      setState(() {
        tarefaOcupada = null;
      });

      mostrarMensagem(e.toString().replaceFirst("Exception: ", ""));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Color(0xFF3F51B5)),
        title: const Text(
          "Tarefas",
          style: TextStyle(
            color: Color(0xFF3F51B5),
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      floatingActionButton: carregando || erro != null
          ? null
          : FloatingActionButton.extended(
              key: const Key("botao_nova_tarefa"),
              onPressed: () => abrirFormulario(),
              backgroundColor: const Color(0xFF3F51B5),
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text("Nova tarefa"),
            ),
      body: carregando
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF3F51B5)),
            )
          : erro != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 48,
                          color: Color(0xFF3F51B5),
                        ),
                        const SizedBox(height: 12),
                        Text(erro!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: () {
                            setState(() {
                              carregando = true;
                              erro = null;
                            });
                            carregarDados();
                          },
                          child: const Text("Tentar novamente"),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  color: const Color(0xFF3F51B5),
                  onRefresh: carregarDados,
                  child: tarefas.isEmpty
                      ? ListView(
                          padding: const EdgeInsets.all(24),
                          children: const [
                            SizedBox(height: 80),
                            Icon(
                              Icons.task_alt_rounded,
                              color: Color(0xFF3F51B5),
                              size: 56,
                            ),
                            SizedBox(height: 18),
                            Text(
                              "Nenhuma tarefa criada",
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF263238),
                              ),
                            ),
                            SizedBox(height: 10),
                            Text(
                              "Toque em \"Nova tarefa\" para atribuir uma tarefa a um paciente.",
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey, height: 1.4),
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
                          itemCount: tarefas.length,
                          itemBuilder: (context, index) {
                            final tarefa = tarefas[index] as Map<String, dynamic>;
                            final concluida = tarefa["status"] == "concluida";
                            final ocupada = tarefaOcupada == tarefa["id"];

                            return Container(
                              margin: const EdgeInsets.only(bottom: 14),
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          tarefa["nome"] ?? "Tarefa",
                                          style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF263238),
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: "Editar",
                                        onPressed: ocupada
                                            ? null
                                            : () => abrirFormulario(tarefa: tarefa),
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          color: Color(0xFF3F51B5),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: "Excluir",
                                        onPressed: ocupada ? null : () => excluir(tarefa),
                                        icon: const Icon(
                                          Icons.delete_outline,
                                          color: Colors.redAccent,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if ((tarefa["descricao"] ?? "").toString().isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      tarefa["descricao"].toString(),
                                      style: const TextStyle(
                                        color: Colors.black87,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.person_outline,
                                        size: 18,
                                        color: Colors.grey,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          nomePaciente(tarefa["pacienteId"]),
                                          style: const TextStyle(color: Colors.grey),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFE8EAF6),
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                        child: Text(
                                          "+${tarefa["pontos"] ?? 0} pontos",
                                          style: const TextStyle(
                                            color: Color(0xFF3F51B5),
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    concluida ? "Concluída" : "Pendente",
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: concluida
                                          ? Colors.green
                                          : const Color(0xFF3F51B5),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}

class _FormularioTarefa extends StatefulWidget {
  final List<dynamic> pacientes;
  final Map<String, dynamic>? tarefa;

  const _FormularioTarefa({
    required this.pacientes,
    this.tarefa,
  });

  @override
  State<_FormularioTarefa> createState() => _FormularioTarefaState();
}

class _FormularioTarefaState extends State<_FormularioTarefa> {
  late final TextEditingController nomeController;
  late final TextEditingController descricaoController;
  late final TextEditingController pontosController;
  int? pacienteId;
  String? erro;

  @override
  void initState() {
    super.initState();
    final tarefa = widget.tarefa;
    nomeController = TextEditingController(text: tarefa?["nome"]?.toString() ?? "");
    descricaoController =
        TextEditingController(text: tarefa?["descricao"]?.toString() ?? "");
    pontosController =
        TextEditingController(text: (tarefa?["pontos"] ?? 10).toString());
    pacienteId = tarefa?["pacienteId"] as int? ??
        (widget.pacientes.length == 1 ? widget.pacientes.first["id"] as int : null);
  }

  @override
  void dispose() {
    nomeController.dispose();
    descricaoController.dispose();
    pontosController.dispose();
    super.dispose();
  }

  void salvar() {
    final nome = nomeController.text.trim();
    final pontos = int.tryParse(pontosController.text.trim());

    if (pacienteId == null) {
      setState(() => erro = "Escolha um paciente.");
      return;
    }

    if (nome.isEmpty) {
      setState(() => erro = "O nome da tarefa é obrigatório.");
      return;
    }

    if (pontos == null || pontos < 0) {
      setState(() => erro = "Informe os pontos com um número inteiro maior ou igual a zero.");
      return;
    }

    Navigator.pop(context, {
      "nome": nome,
      "descricao": descricaoController.text.trim(),
      "pontos": pontos,
      "pacienteId": pacienteId,
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        24,
        24,
        24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.tarefa == null ? "Nova tarefa" : "Editar tarefa",
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Color(0xFF263238),
              ),
            ),
            const SizedBox(height: 18),
            DropdownButtonFormField<int>(
              key: const Key("campo_paciente_tarefa"),
              initialValue: pacienteId,
              decoration: const InputDecoration(
                labelText: "Paciente",
                border: OutlineInputBorder(),
              ),
              items: widget.pacientes
                  .map(
                    (paciente) => DropdownMenuItem<int>(
                      value: paciente["id"] as int,
                      child: Text((paciente["nome"] ?? "Paciente").toString()),
                    ),
                  )
                  .toList(),
              onChanged: (valor) => setState(() => pacienteId = valor),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key("campo_nome_tarefa"),
              controller: nomeController,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: "Nome da tarefa",
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key("campo_descricao_tarefa"),
              controller: descricaoController,
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: "Descrição",
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key("campo_pontos_tarefa"),
              controller: pontosController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: "Pontos",
                border: OutlineInputBorder(),
              ),
            ),
            if (erro != null) ...[
              const SizedBox(height: 12),
              Text(erro!, style: const TextStyle(color: Colors.red)),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                key: const Key("botao_salvar_tarefa"),
                onPressed: salvar,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF3F51B5),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  "Salvar",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Chamadas de tarefas deste arquivo (não depende de mudanças no api_service.dart).
class _TarefasApi {
  static String _mensagem(http.Response response, String padrao) {
    try {
      final dados = jsonDecode(utf8.decode(response.bodyBytes));
      if (dados is Map && dados["mensagem"] != null) {
        return dados["mensagem"].toString();
      }
    } catch (_) {}
    return padrao;
  }

  static Future<http.Response> _enviar(Future<http.Response> chamada) async {
    try {
      return await chamada.timeout(const Duration(seconds: 15));
    } catch (e) {
      throw Exception(
        "Não foi possível conectar à API (${ApiService.baseUrl}). "
        "Confira se o backend está rodando. Detalhe: $e",
      );
    }
  }

  static Map<String, String> _headers(String token) => {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      };

  static Future<void> cadastrarTarefa(Map<String, dynamic> tarefa, String token) async {
    final response = await _enviar(http.post(
      Uri.parse("${ApiService.baseUrl}/tarefas/cadastrar"),
      headers: _headers(token),
      body: jsonEncode(tarefa),
    ));
    if (response.statusCode != 201) {
      throw Exception(_mensagem(response, "Erro ao criar tarefa"));
    }
  }

  static Future<void> editarTarefa(int id, Map<String, dynamic> tarefa, String token) async {
    final response = await _enviar(http.put(
      Uri.parse("${ApiService.baseUrl}/tarefas/atualizar/$id"),
      headers: _headers(token),
      body: jsonEncode(tarefa),
    ));
    if (response.statusCode != 200) {
      throw Exception(_mensagem(response, "Erro ao editar tarefa"));
    }
  }

  static Future<void> excluirTarefa(int id, String token) async {
    final response = await _enviar(http.delete(
      Uri.parse("${ApiService.baseUrl}/tarefas/excluir/$id"),
      headers: _headers(token),
    ));
    if (response.statusCode != 200) {
      throw Exception(_mensagem(response, "Erro ao excluir tarefa"));
    }
  }
}