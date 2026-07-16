class WorkoutModel {
  final String id;
  final String userId;
  final String userName;
  final String name;
  final String date;
  final int duration;
  final int caloriesBurned;
  final List<ExerciseModel> exercises;

  WorkoutModel({
    required this.id,
    required this.userId,
    required this.userName,
    required this.name,
    required this.date,
    required this.duration,
    required this.caloriesBurned,
    required this.exercises,
  });

  factory WorkoutModel.fromFirestore(Map<String, dynamic> data, String id) {
    List<ExerciseModel> exerciseList = [];
    if (data['exercises'] != null) {
      exerciseList = (data['exercises'] as List)
          .map((e) => ExerciseModel.fromFirestore(e))
          .toList();
    }
    
    return WorkoutModel(
      id: id,
      userId: data['userId'] ?? '',
      userName: data['userName'] ?? '',
      name: data['name'] ?? '',
      date: data['date'] ?? DateTime.now().toIso8601String(),
      duration: data['duration'] ?? 0,
      caloriesBurned: data['caloriesBurned'] ?? 0,
      exercises: exerciseList,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'userName': userName,
      'name': name,
      'date': date,
      'duration': duration,
      'caloriesBurned': caloriesBurned,
      'exercises': exercises.map((e) => e.toFirestore()).toList(),
    };
  }
}

class ExerciseModel {
  final String name;
  final int sets;
  final int reps;
  final double weight;

  ExerciseModel({
    required this.name,
    required this.sets,
    required this.reps,
    required this.weight,
  });

  factory ExerciseModel.fromFirestore(Map<String, dynamic> data) {
    return ExerciseModel(
      name: data['name'] ?? '',
      sets: data['sets'] ?? 0,
      reps: data['reps'] ?? 0,
      weight: data['weight'] ?? 0.0,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'sets': sets,
      'reps': reps,
      'weight': weight,
    };
  }
}